--!strict
-- Server-side trades. Each player offers item uids; any offer change clears both
-- confirmations; the swap runs only when both confirm. A player is in at most one trade,
-- and the commit re-checks ownership, so an item can never be traded twice (no dupes).
-- Offered items are in escrow until the trade closes: sell/equip code checks `escrowed`.
-- Paid (Robux-bought) items trade only when both players' PolicyService info has
-- IsPaidItemTradingAllowed; without `paidTradingAllowed` they never trade.

local Inventory = require("./Inventory")

export type Options = {
	inventory: Inventory.Inventory,
	getData: (player: any) -> any,
	-- Optional fairness check on server-side values: bigger side <= ratio * smaller side.
	maxValueRatio: number?,
	-- Cached PolicyService:GetPolicyInfoForPlayerAsync(player).IsPaidItemTradingAllowed.
	paidTradingAllowed: ((player: any) -> boolean)?,
}

local Trades = {}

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
		for _, move in { { dataA, dataB, giveA }, { dataB, dataA, giveB } } do
			for _, uid in move[3] do
				local item = inventory:remove(move[1], uid) :: Inventory.Item
				inventory:add(move[2], item.id)
			end
		end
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
		if busy[player] ~= trade or not valid(player, uids) then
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
		if busy[player] ~= trade then
			return false, "not in this trade"
		end
		trade.confirmed[player] = true
		if not (trade.confirmed[trade.players[1]] and trade.confirmed[trade.players[2]]) then
			return true, nil
		end
		self.close(trade)
		return swap(trade)
	end

	return self
end

return Trades
