--!strict
-- Unit trading between matches (pure; the server owns every trade). Each side offers up to
-- Trade.SIZE unit ids it owns; any offer change clears both confirmations, and the swap runs
-- only when both confirm. The swap re-checks ownership (no dupes) and fairness by the units'
-- spec value. A traded unit keeps its level; the giver loses it (and it leaves their loadout),
-- and each side keeps at least one unit.

local Trade = {}

Trade.SIZE = 2
Trade.MAX_VALUE_RATIO = 10 -- adjacent rarities trade; a Common for a Mythic does not

local function unitValue(config: any, id: string): number
	for _, unit in config.collection.collectibles do
		if unit.id == id then
			return unit.value
		end
	end
	return 0
end

-- True when `data` owns every id in `ids` (at most SIZE, no repeats) and keeps a unit after.
function Trade.valid(data: any, ids: { string }): boolean
	if #ids > Trade.SIZE then
		return false
	end
	local owned = 0
	for _ in data.units do
		owned += 1
	end
	for i, id in ids do
		if not data.units[id] or table.find(ids, id) ~= i then
			return false
		end
	end
	return owned - #ids >= 1
end

function Trade.new(a: any, b: any): any
	return { players = { a, b }, offers = { [a] = {}, [b] = {} }, confirmed = {} }
end

-- Sets `player`'s offer; clears both confirmations. False for an invalid offer.
function Trade.offer(trade: any, player: any, data: any, ids: { string }): boolean
	if not trade.offers[player] or not Trade.valid(data, ids) then
		return false
	end
	trade.offers[player], trade.confirmed = table.clone(ids), {}
	return true
end

local function move(from: any, to: any, id: string)
	local level = from.units[id]
	from.units[id] = nil
	to.units[id] = math.max(to.units[id] or 0, level)
	local slot = table.find(from.loadout, id)
	if slot then
		table.remove(from.loadout, slot)
	end
	if #from.loadout == 0 then
		from.loadout = { (next(from.units)) }
	end
end

-- Confirms for `player`. Once both have, re-checks both offers and swaps: returns "swapped",
-- "waiting" (only one side confirmed) or a reason the trade failed (it then ends).
function Trade.confirm(config: any, trade: any, player: any, dataOf: (player: any) -> any): string
	trade.confirmed[player] = true
	local a, b = trade.players[1], trade.players[2]
	if not (trade.confirmed[a] and trade.confirmed[b]) then
		return "waiting"
	end
	local dataA, dataB = dataOf(a), dataOf(b)
	local giveA, giveB = trade.offers[a], trade.offers[b]
	if not (dataA and dataB and Trade.valid(dataA, giveA) and Trade.valid(dataB, giveB)) then
		return "units changed"
	elseif #giveA == 0 or #giveB == 0 then
		return "both sides must offer"
	end
	for _, id in giveA do
		if table.find(giveB, id) then
			return "same unit on both sides"
		end
	end
	local valueA, valueB = 0, 0
	for _, id in giveA do
		valueA += unitValue(config, id)
	end
	for _, id in giveB do
		valueB += unitValue(config, id)
	end
	if math.max(valueA, valueB) > Trade.MAX_VALUE_RATIO * math.min(valueA, valueB) then
		return "trade too uneven"
	end
	for _, id in giveA do
		move(dataA, dataB, id)
	end
	for _, id in giveB do
		move(dataB, dataA, id)
	end
	return "swapped"
end

-- One side's view of an open trade, built on the server: its own offered ids, the other
-- side's unit names, and the confirmations as { mine, theirs }.
function Trade.view(config: any, trade: any, player: any, other: any): any
	local theirs = {}
	for _, id in trade.offers[other] do
		for _, unit in config.collection.collectibles do
			if unit.id == id then
				table.insert(theirs, unit.name)
			end
		end
	end
	local confirmed = { trade.confirmed[player] == true, trade.confirmed[other] == true }
	return { mine = trade.offers[player], theirs = theirs, confirmed = confirmed }
end

-- The offer after tapping `id`: adds it, or takes it back if already offered (client side).
function Trade.toggle(current: { string }, id: string): { string }
	local offer = table.clone(current)
	local index = table.find(offer, id)
	if index then
		table.remove(offer, index)
	else
		table.insert(offer, id)
	end
	return offer
end

return Trade
