--!strict
-- Crop trading (pure; the server owns every trade). Each side offers up to Trade.SIZE of its
-- crops waiting to be sold, named by variant key (`glowbean/Shimmering`); any offer change
-- clears both confirmations, and the swap runs only when both confirm. The swap re-checks
-- that both still hold their crops (no dupes) and that the sides are fair by base value.
-- A received crop fills the receiver's index, so trading is how a friend helps finish a set.

local Rules = require("./Rules")

local Trade = {}

Trade.SIZE = 3
Trade.MAX_VALUE_RATIO = 4 -- a Giant for a few plain crops trades; a Shimmering for one does not

local function split(key: string): (string, string?)
	local seed, mutation = string.match(key, "^([^/]+)/(.+)$")
	return seed or key, if mutation == "Plain" then nil else mutation
end

-- Positions in data.crops holding the offered keys, or nil when any is missing.
local function find(data: any, keys: { string }): { number }?
	local used, found = {}, {}
	for _, key in keys do
		local hit = nil
		for i, crop in data.crops do
			if not used[i] and Rules.variant(crop.seed, crop.mutation) == key then
				hit = i
				break
			end
		end
		if not hit then
			return nil
		end
		used[hit] = true
		table.insert(found, hit)
	end
	return found
end

-- True when `data` holds every offered crop (at most SIZE).
function Trade.valid(data: any, keys: { string }): boolean
	return #keys <= Trade.SIZE and find(data, keys) ~= nil
end

-- Base sell value of an offer (no set bonus), for the fairness check.
function Trade.value(config: any, keys: { string }): number
	local total = 0
	for _, key in keys do
		local seed, mutation = split(key)
		total += Rules.value(config, { seed = seed, mutation = mutation })
	end
	return total
end

function Trade.new(a: any, b: any): any
	return { players = { a, b }, offers = { [a] = {}, [b] = {} }, confirmed = {} }
end

-- Sets `player`'s offer; clears both confirmations. False for an invalid offer.
function Trade.offer(trade: any, player: any, data: any, keys: { string }): boolean
	if not trade.offers[player] or not Trade.valid(data, keys) then
		return false
	end
	trade.offers[player], trade.confirmed = table.clone(keys), {}
	return true
end

local function fair(config: any, a: { string }, b: { string }): boolean
	local va, vb = Trade.value(config, a), Trade.value(config, b)
	return va > 0 and vb > 0 and math.max(va, vb) <= Trade.MAX_VALUE_RATIO * math.min(va, vb)
end

local function move(from: any, to: any, keys: { string }, at: { number })
	table.sort(at, function(x, y)
		return x > y
	end)
	for _, i in at do
		table.remove(from.crops, i)
	end
	for _, key in keys do
		local seed, mutation = split(key)
		table.insert(to.crops, { seed = seed, mutation = mutation })
		to.index[key] = true
	end
end

-- Confirms for `player` (`datas[p]` is each side's live save). When both have confirmed,
-- re-checks and swaps; returns "swapped", "waiting" or nil and a reason.
function Trade.confirm(config: any, trade: any, player: any, datas: any): (string?, string?)
	if not trade.offers[player] then
		return nil, "not in this trade"
	end
	trade.confirmed[player] = true
	local a, b = trade.players[1], trade.players[2]
	if not (trade.confirmed[a] and trade.confirmed[b]) then
		return "waiting", nil
	end
	if not datas[a] or not datas[b] then
		return nil, "a player left"
	end
	local offerA, offerB = trade.offers[a], trade.offers[b]
	local atA, atB = find(datas[a], offerA), find(datas[b], offerB)
	if not atA or not atB or #offerA > Trade.SIZE or #offerB > Trade.SIZE then
		trade.confirmed = {}
		return nil, "a crop is gone"
	elseif not fair(config, offerA, offerB) then
		trade.confirmed = {}
		return nil, "unfair trade"
	end
	move(datas[a], datas[b], offerA, atA :: { number })
	move(datas[b], datas[a], offerB, atB :: { number })
	return "swapped", nil
end

-- What `player`'s panel shows of an open trade: both offers and who has confirmed.
function Trade.view(trade: any, player: any): any
	local other = if trade.players[1] == player then trade.players[2] else trade.players[1]
	return {
		mine = trade.offers[player],
		theirs = trade.offers[other],
		confirmed = { trade.confirmed[player] == true, trade.confirmed[other] == true },
	}
end

return Trade
