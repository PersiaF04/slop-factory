--!strict
-- Owned collectibles in the player's save: data.inventory[uid] = { id, equipped }.
-- Uids are server-issued strings ("i1", "i2", ...) so saves stay string-keyed.

local Collectibles = require("./Collectibles")

export type Item = { id: string, equipped: boolean }
export type Options = {
	collection: Collectibles.Collection,
	capacity: number,
	-- Fixed count, or a per-save count (#976's +1 critter slot rebirth perk reads rebirths).
	slots: number | (data: any) -> number,
}

local Inventory = {}
Inventory.__index = Inventory

export type Inventory = typeof(setmetatable({} :: Options, Inventory))

function Inventory.new(options: Options): Inventory
	return setmetatable(options, Inventory)
end

local function items(data: any): { [string]: Item }
	data.inventory = data.inventory or {}
	return data.inventory
end

function Inventory.count(_self: Inventory, data: any): number
	local n = 0
	for _ in items(data) do
		n += 1
	end
	return n
end

function Inventory.add(self: Inventory, data: any, id: string): (string?, string?)
	if not self.collection.byId[id] then
		return nil, `unknown collectible {id}`
	end
	if self:count(data) >= self.capacity then
		return nil, "inventory full"
	end
	data.nextUid = (data.nextUid or 0) + 1
	local uid = `i{data.nextUid}`
	items(data)[uid] = { id = id, equipped = false }
	return uid, nil
end

function Inventory.remove(_self: Inventory, data: any, uid: string): Item?
	local item = items(data)[uid]
	items(data)[uid] = nil
	return item
end

function Inventory.equipped(self: Inventory, data: any): { Collectibles.Collectible }
	local list = {}
	for _, item in items(data) do
		if item.equipped then
			table.insert(list, self.collection.byId[item.id])
		end
	end
	return list
end

function Inventory.setEquipped(
	self: Inventory,
	data: any,
	uid: string,
	equipped: boolean
): (boolean, string?)
	local item = items(data)[uid]
	if not item then
		return false, "not owned"
	end
	local slots = self.slots
	if
		equipped
		and not item.equipped
		and #self:equipped(data) >= (if type(slots) == "function" then slots(data) else slots)
	then
		return false, "no free slot"
	end
	item.equipped = equipped
	return true, nil
end

-- Equipped collectibles' bonuses, for the "pet" source of a Multipliers stack.
function Inventory.bonuses(self: Inventory, data: any): { number }
	local list = {}
	for _, collectible in self:equipped(data) do
		table.insert(list, collectible.bonus or 0)
	end
	return list
end

return Inventory
