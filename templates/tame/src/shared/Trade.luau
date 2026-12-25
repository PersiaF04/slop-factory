--!strict
-- Tame trading on the framework's Trades (escrow, both confirm, no dupes): this adapts the
-- roster to the Inventory shape Trades expects. Followers count as equipped, so they can't
-- be offered. A traded creature arrives at bond 0: bond is with its tamer, so trading can't
-- buy zone access. Server-side; pure apart from the data it is given.

local Rules = require("./Rules")

local Trade = {}

Trade.SIZE = 3 -- creatures per side
Trade.MAX_VALUE_RATIO = 4 -- the bigger side is worth at most 4x the smaller (no lopsided scams)

-- Trade panel strings (string table, never literals in the client).
Trade.TEXT = {
	ask = "Trade with %s",
	asked = "%s wants to trade: tap Trade with %s",
	offers = "Trading with %s\nYou offer %d (tap your roster)\nThey offer: %s",
	confirm = "Confirm",
	waiting = "Waiting for them",
	cancel = "Cancel",
}

function Trade.label(key: string, ...: any): string
	return string.format(Trade.TEXT[key], ...)
end

-- The offer with `uid` added, or removed when it is already in (at most SIZE).
function Trade.toggle(offer: { string }, uid: string): { string }
	local next = table.clone(offer)
	local at = table.find(next, uid)
	if at then
		table.remove(next, at)
	elseif #next < Trade.SIZE then
		table.insert(next, uid)
	end
	return next
end

-- What Trades' getData returns: the roster as an inventory, with the real save behind it.
-- `extra` is the player's pass roster slots, so capacity is checked per player. It shares the
-- save's `pendingTrades`, so the Trades journal (#583) lands in the real save.
function Trade.view(data: any, extra: number): any
	local inventory = {}
	for uid, creature in data.roster do
		inventory[uid] = { id = creature.id, equipped = creature.following == true }
	end
	return { inventory = inventory, save = data, extra = extra, pendingTrades = data.pendingTrades }
end

-- The Inventory stand-in for Trades.new({ inventory = ... }). `collection` is
-- Collectibles.new(config.collection) (Trades reads byId[id].value).
function Trade.inventory(config: any, collection: any): any
	local self = { collection = collection, capacity = config.roster.slots }
	function self.count(_: any, view: any): number
		return Rules.rosterSize(view.save) - view.extra
	end
	function self.remove(_: any, view: any, uid: string): any
		local creature = view.save.roster[uid]
		view.save.roster[uid] = nil
		return creature and { id = creature.id, equipped = false }
	end
	function self.add(_: any, view: any, id: string): string
		view.save.nextUid += 1
		local uid = `c{view.save.nextUid}`
		view.save.roster[uid] = { id = id, bond = 0 }
		return uid
	end
	return self
end

-- Remote check for an offer: a list of at most SIZE short uid strings.
function Trade.uidList(value: any): boolean
	if type(value) ~= "table" or #value > Trade.SIZE then
		return false
	end
	local count = 0
	for key, uid in value do
		count += 1
		if type(key) ~= "number" or type(uid) ~= "string" or #uid > 16 then
			return false
		end
	end
	return count == #value
end

-- Both must ask: `asked[a] = b` records a's request; true once b has asked a too.
function Trade.ask(asked: { [any]: any }, a: any, b: any): boolean
	if a == b then
		return false
	end
	asked[a] = b
	if asked[b] == a then
		asked[a], asked[b] = nil, nil
		return true
	end
	return false
end

return Trade
