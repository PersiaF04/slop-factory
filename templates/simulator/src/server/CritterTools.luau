--!strict
-- Critter inventory tools (#1209): the server half. Equip Best, the lock on a favourite and
-- multi-select release run shared/CritterShelf's rules on the save; the client only sends
-- intents. Every remote goes through init's `remote` (schema check and rate limit), and an
-- action syncs the inventory once, never per critter.

local CritterTools = {}

export type Deps = {
	config: any,
	shelf: any, -- ReplicatedStorage.Simulator.CritterShelf
	remote: (name: string, schema: { any }, handler: (any, any, ...any) -> ()) -> (),
	inventory: any, -- framework Inventory: slots(data) is the real equip total
	held: (player: any, uid: string) -> boolean, -- in an open trade's escrow
	petOf: (config: any, id: string) -> any, -- Rules.pet
	sync: (player: any, data: any) -> (), -- shows the pets and fires InventorySync
	analytics: any,
}

local function slotsOf(inventory: any, data: any): number
	local slots = inventory.slots
	return if type(slots) == "function" then slots(data) else slots
end

function CritterTools.mount(deps: Deps)
	local CritterShelf = deps.shelf
	deps.remote("EquipBest", {}, function(player, data)
		local function held(uid: string): boolean
			return deps.held(player, uid)
		end
		local items, slots = data.inventory or {}, slotsOf(deps.inventory, data)
		for uid, item in items do -- an offered worn critter keeps its slot
			slots -= if item.equipped and held(uid) then 1 else 0
		end
		local picked = CritterShelf.best(deps.config, items, math.max(slots, 0), held, deps.petOf)
		local keep = {}
		for _, uid in picked do
			keep[uid] = true
		end
		for uid, item in items do -- an offered critter stays as the trade saw it
			if not held(uid) then
				item.equipped = keep[uid] == true
			end
		end
		deps.analytics.custom(player, "CritterEquipBest", #picked)
		deps.sync(player, data)
	end)

	local batch = table.create(CritterShelf.BATCH, "string(0,16)?")
	-- One tap locks (or unlocks) the whole selection: the flag, then up to BATCH uids.
	deps.remote(
		"LockCritters",
		{ "boolean", table.unpack(batch) },
		function(player, data, locked, ...)
			local changed = 0
			for i, uid in { ... } do
				local item = i <= CritterShelf.BATCH and data.inventory and data.inventory[uid]
				if item and (item.locked == true) ~= locked then
					item.locked = if locked then true else nil -- unlocked saves stay as they were
					changed += 1
				end
			end
			if changed > 0 then
				deps.analytics.custom(player, "CritterLocked", if locked then changed else 0)
				deps.sync(player, data)
			end
		end
	)

	deps.remote("ReleaseCritters", batch, function(player, data, ...)
		local gone = CritterShelf.releasable(data.inventory, { ... }, function(uid)
			return deps.held(player, uid)
		end)
		if #gone > 0 then
			for _, uid in gone do
				deps.inventory:remove(data, uid)
			end
			deps.analytics.custom(player, "CritterReleased", #gone)
			deps.sync(player, data)
		end
	end)
end

return CritterTools
