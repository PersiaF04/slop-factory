--!strict
-- Pure HUD model for the collector client: which rows to list and which buttons are live.
-- The client only displays these and sends intents; the server re-checks everything.

local Rules = require("./Rules")

local View = {}

local function label(collection: any, id: string): string
	local character = collection.byId[id]
	return if character then `{character.name} ({character.rarity})` else id
end

-- Live belt offers, cheapest first, with whether the player's cash covers the price.
function View.belt(collection: any, offers: any, now: number, cash: number): { any }
	local rows = {}
	for uid, offer in offers do
		local price = collection.byId[offer.id].value
		if offer.expires > now then
			local text = `{label(collection, offer.id)}  ${price}`
			table.insert(rows, { uid = uid, text = text, price = price, canBuy = cash >= price })
		end
	end
	table.sort(rows, function(a, b)
		return a.price < b.price or (a.price == b.price and a.uid < b.uid)
	end)
	return rows
end

-- The player's characters by name, placed ones first.
function View.inventory(collection: any, items: any): { any }
	local rows = {}
	for uid, item in items do
		local text = label(collection, item.id)
		table.insert(rows, { uid = uid, text = text, placed = item.equipped })
	end
	table.sort(rows, function(a, b)
		return (a.placed and not b.placed) or (a.placed == b.placed and a.text < b.text)
	end)
	return rows
end

-- Another player's base the local player stands in (within `range` of its centre).
function View.baseAt(bases: any, me: string, x: number, z: number, range: number): string?
	for userId, base in bases do
		local bx, bz = Rules.baseCenter(base.plot)
		if userId ~= me and math.sqrt((x - bx) ^ 2 + (z - bz) ^ 2) <= range then
			return userId
		end
	end
	return nil
end

-- What can be grabbed from a base: placed, not already carried, and nothing while locked.
function View.grabbable(collection: any, base: any): { any }
	local rows = {}
	for uid, id in if base.locked then {} else base.placed do
		if not base.carried[uid] then
			table.insert(rows, { uid = uid, text = `Grab {label(collection, id)}` })
		end
	end
	table.sort(rows, function(a, b)
		return a.uid < b.uid
	end)
	return rows
end

-- Players within `range` of the local player, nearest first: who "Tag thief" aims at.
-- `others` lists { userId, offset } with the offset from the local player as { x, y, z }.
function View.inReach(others: { any }, range: number): { number }
	local near = {}
	for _, other in others do
		local x, y, z = table.unpack(other.offset)
		local distance = math.sqrt(x * x + y * y + z * z)
		if distance <= range then
			table.insert(near, { userId = other.userId, distance = distance })
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local ids = {}
	for _, entry in near do
		table.insert(ids, entry.userId)
	end
	return ids
end

return View
