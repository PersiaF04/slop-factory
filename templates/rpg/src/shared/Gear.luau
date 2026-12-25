--!strict
-- Rpg gear: drops by rarity tier from killed enemies, kept in a framework Inventory over
-- config.gear, one item equipped per slot, and the equipped stat bonus. Server only rolls.

local Gear = {}

-- Number of distinct gear slots: the Inventory's `slots` (one equipped per slot).
function Gear.slots(config: any): number
	local seen, count = {}, 0
	for _, item in config.gear.collectibles do
		if not seen[item.slot] then
			seen[item.slot], count = true, count + 1
		end
	end
	return count
end

-- Kills in a row without a drop before the next kill is sure to drop (gear.pity overrides).
Gear.PITY = 8

-- The gear a kill drops, or nil: enemy.drop is the chance, then `draw()` rolls the
-- published tier odds (Odds.roll on the gear Collection). `random` is server RNG in [0, 1).
-- With a save, data.pity counts dry kills and the pity-th one always drops (bad luck still
-- builds toward something); a drop resets it.
function Gear.drop(
	enemy: any,
	random: () -> number,
	draw: () -> any,
	data: any?,
	every: number?
): any
	local lucky = data ~= nil and data.pity + 1 >= (every or Gear.PITY)
	if random() < enemy.drop or lucky then
		if data then
			data.pity = 0
		end
		return draw()
	end
	if data then
		data.pity += 1
	end
	return nil
end

-- Equips an owned item, taking off whatever is in the same slot.
function Gear.equip(inventory: any, data: any, uid: any): (boolean, string?)
	local item = type(uid) == "string" and data.inventory and data.inventory[uid]
	if not item then
		return false, "not owned"
	end
	local slot = inventory.collection.byId[item.id].slot
	for other, owned in data.inventory do
		if other ~= uid and owned.equipped and inventory.collection.byId[owned.id].slot == slot then
			owned.equipped = false
		end
	end
	return inventory:setEquipped(data, uid, true)
end

-- Summed stats of equipped gear, in Rules.STATS order.
function Gear.bonus(inventory: any, data: any): { number }
	local total = { 0, 0, 0, 0 }
	for _, item in inventory:equipped(data) do
		for index, value in item.stats do
			total[index] += value
		end
	end
	return total
end

return Gear
