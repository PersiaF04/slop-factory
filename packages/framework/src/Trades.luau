--!strict
-- Server-side trades. Each player offers item uids; any offer change clears both
-- confirmations; the swap runs only when both confirm. A player is in at most one trade,
-- and the commit re-checks ownership, so an item can never be traded twice (no dupes).
-- Offered items are in escrow until the trade closes: sell/equip code checks `escrowed`.
-- Paid (Robux-bought) items trade only when both players' PolicyService info has
-- IsPaidItemTradingAllowed; without `paidTradingAllowed` they never trade.
-- Trade journal adapted from paradoxum-games/lyra (MIT, Copyright (c) 2024 Paradoxum Games):
-- the swap first writes a record of what each side gives and gets into both saves'
-- `pendingTrades`, persists both, then applies it with `Trades.recover`, which a server also
-- runs on profile load. Each save holds its items and its record together, so after a crash
-- every side finishes the same trade from its own record: never owned twice, never lost.
-- Only a crash between the two step-1 saves (one Save call apart) is not covered.

local Inventory = require("./Inventory")

export type Options = {
	inventory: Inventory.Inventory,
	getData: (player: any) -> any,
	-- Optional fairness check on server-side values: bigger side <= ratio * smaller side.
	maxValueRatio: number?,
	-- Cached PolicyService:GetPolicyInfoForPlayerAsync(player).IsPaidItemTradingAllowed.
	paidTradingAllowed: ((player: any) -> boolean)?,
	-- Saves both players' profiles once the journal is written. It may yield until both saves
	-- land (ProfileStore's Save only queues one: wait for OnAfterSave); the trade stays open,
	-- its items escrowed and its offers locked, until the swap is applied.
	persist: ((a: any, b: any) -> ())?,
}

local Trades = {}
local journalled = 0

-- Finishes every journalled trade in `data`: removes the uids it gives, adds the items it gets,
-- then drops the record, in one table. Running it again changes nothing. Returns how many ran.
function Trades.recover(inventory: Inventory.Inventory, data: any): number
	local ids = {}
	for id in data.pendingTrades or {} do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local record = data.pendingTrades[id]
		for _, uid in record.give do
			inventory:remove(data, uid)
		end
		-- `get` stays plain ids so an older build still grants the pet; upgrades sit in
		-- `extras`, a list of {i, form, enchant, power} keyed into `get` by position.
		-- (Journals the table-entry interim wrote read their extras from the entry itself.)
		local extraByIndex = {}
		for _, extra in record.extras or {} do
			extraByIndex[extra.i] = extra
		end
		for i, item in record.get do
			local uid = inventory:add(data, if type(item) == "table" then item.id else item)
			local extra = extraByIndex[i] or (type(item) == "table" and item)
			local got = uid and data.inventory and data.inventory[uid]
			if got and extra then
				got.form, got.enchant, got.power = extra.form, extra.enchant, extra.power
			end
		end
		data.pendingTrades[id] = nil
	end
	return #ids
end

-- Trade handshake: records that `a` asked `b`; true once both have asked each other.
function Trades.ask(asked: { [any]: any }, a: any, b: any): boolean
	if a == b then
		return false
	elseif asked[b] == a then
		asked[a], asked[b] = nil, nil
		return true
	end
	asked[a] = b
	return false
end

function Trades.new(options: Options)
	local busy: { [any]: any } = {}
	local inventory = options.inventory

	local function value(uids: { string }, data: any): number
		local total = 0
		for _, uid in uids do
			total += inventory.collection.byId[data.inventory[uid].id].value
		end
		return total
	end

	local function valid(player: any, uids: { string }): boolean
		local data, seen = options.getData(player), {}
		for _, uid in uids do
			local item = data and data.inventory and data.inventory[uid]
			if not item or item.equipped or seen[uid] then
				return false
			end
			seen[uid] = true
		end
		return data ~= nil
	end

	-- Paid items need both players to be allowed paid-item trading.
	local function paidOk(trade: any, player: any, uids: { string }): boolean
		local allowed = options.paidTradingAllowed
		local data = options.getData(player)
		for _, uid in uids do
			if inventory.collection.byId[data.inventory[uid].id].paid then
				if not (allowed and allowed(trade.players[1]) and allowed(trade.players[2])) then
					return false
				end
			end
		end
		return true
	end

	local function swap(trade: any): (boolean, string?)
		local a, b = trade.players[1], trade.players[2]
		local giveA, giveB = trade.offers[a], trade.offers[b]
		if not valid(a, giveA) or not valid(b, giveB) then
			return false, "items changed"
		end
		local dataA, dataB = options.getData(a), options.getData(b)
		local valueA, valueB = value(giveA, dataA), value(giveB, dataB)
		local ratio = options.maxValueRatio
		if ratio and math.max(valueA, valueB) > ratio * math.min(valueA, valueB) then
			return false, "trade too uneven"
		end
		local capacity = inventory.capacity
		if
			inventory:count(dataA) - #giveA + #giveB > capacity
			or inventory:count(dataB) - #giveB + #giveA > capacity
		then
			return false, "inventory full"
		end
		journalled += 1
		local id = `{os.time()}-{journalled}`
		for _, side in { { dataA, giveA, dataB, giveB }, { dataB, giveB, dataA, giveA } } do
			-- `get` stays plain ids so an older build's recovery still grants the pet; the
			-- item's upgrades ride in `extras`, a list keyed to `get` by position (#888).
			local get, extras = {}, nil
			for i, uid in side[4] do
				local item = side[3].inventory[uid]
				table.insert(get, item.id)
				if item.form or item.enchant or item.power then
					extras = extras or {}
					table.insert(
						extras,
						{ i = i, form = item.form, enchant = item.enchant, power = item.power }
					)
				end
			end
			side[1].pendingTrades = side[1].pendingTrades or {}
			side[1].pendingTrades[id] = { give = table.clone(side[2]), get = get, extras = extras }
		end
		if options.persist then
			options.persist(a, b)
		end
		Trades.recover(inventory, dataA)
		Trades.recover(inventory, dataB)
		return true, nil
	end

	local self = {}

	function self.open(a: any, b: any): (any, string?)
		if a == b or busy[a] or busy[b] then
			return nil, "already trading"
		end
		local trade = { players = { a, b }, offers = { [a] = {}, [b] = {} }, confirmed = {} }
		busy[a], busy[b] = trade, trade
		return trade, nil
	end

	function self.close(trade: any)
		for _, player in trade.players do
			busy[player] = nil
		end
	end

	-- Call from PlayerRemoving: cancels the player's open trade.
	function self.forget(player: any)
		if busy[player] then
			self.close(busy[player])
		end
	end

	-- True while `uid` sits in the player's offer in an open trade.
	function self.escrowed(player: any, uid: string): boolean
		local trade = busy[player]
		return trade ~= nil and table.find(trade.offers[player], uid) ~= nil
	end

	function self.offer(trade: any, player: any, uids: { string }): (boolean, string?)
		if busy[player] ~= trade or trade.committing or not valid(player, uids) then
			return false, "invalid offer"
		end
		if not paidOk(trade, player, uids) then
			return false, "paid item trading not allowed"
		end
		trade.offers[player], trade.confirmed = table.clone(uids), {}
		return true, nil
	end

	-- Confirms for `player`; when both have confirmed, swaps and closes the trade.
	function self.confirm(trade: any, player: any): (boolean, string?)
		if busy[player] ~= trade or trade.committing then
			return false, "not in this trade"
		end
		trade.confirmed[player] = true
		if not (trade.confirmed[trade.players[1]] and trade.confirmed[trade.players[2]]) then
			return true, nil
		end
		trade.committing = true
		local ok, reason = swap(trade)
		self.close(trade)
		return ok, reason
	end

	return self
end

return Trades
