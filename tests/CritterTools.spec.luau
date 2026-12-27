-- The inventory tools' server half (#1209) on a fake remote: Equip Best wears the strongest
-- without touching an offered critter, a lock toggles once, and a release takes only what
-- CritterShelf allows, each action syncing the save once.
local CritterShelf = require("../templates/simulator/src/shared/CritterShelf")
local CritterTools = require("../templates/simulator/src/server/CritterTools")
local Inventory = require("../packages/framework/src/Inventory")

local PETS = {
	puff = { id = "puff", rarity = "Common", bonus = 1 },
	gale = { id = "gale", rarity = "Rare", bonus = 3 },
}
local CONFIG = {
	collection = { rarities = { { name = "Common" }, { name = "Rare" } } },
	zones = { { id = "z" } },
}

local function rig(offered: string?)
	local state = { handlers = {}, schemas = {}, events = {}, syncs = 0 }
	local data = {
		inventory = {
			i1 = { id = "puff", equipped = true },
			i2 = { id = "gale", equipped = false },
			i3 = { id = "gale", equipped = false },
			i4 = { id = "puff", equipped = false },
		},
	}
	CritterTools.mount({
		config = CONFIG,
		shelf = CritterShelf,
		remote = function(name, schema, handler)
			state.handlers[name], state.schemas[name] = handler, schema
		end,
		inventory = Inventory.new({ collection = {} :: any, capacity = 10, slots = 2 }),
		held = function(_player, uid)
			return uid == offered
		end,
		petOf = function(_config, id)
			return PETS[id]
		end,
		sync = function()
			state.syncs += 1
		end,
		analytics = {
			custom = function(_player, name, value)
				table.insert(state.events, `{name}={value}`)
			end,
		},
	})
	return state, data
end

return function(t)
	t.test("equip best wears the strongest in the real slot count", function()
		local state, data = rig()
		state.handlers.EquipBest("p", data)
		local inv = data.inventory
		t.expect(inv.i2.equipped and inv.i3.equipped, "both gales worn")
		t.expect(not inv.i1.equipped and not inv.i4.equipped, "the puffs come off")
		t.expect(state.events[1] == "CritterEquipBest=2" and state.syncs == 1, state.events[1])
	end)

	t.test("an offered worn critter keeps its slot and its state", function()
		local state, data = rig("i1")
		state.handlers.EquipBest("p", data)
		local inv = data.inventory
		t.expect(inv.i1.equipped and inv.i2.equipped and not inv.i3.equipped, "one slot left")
	end)

	t.test("a lock takes the selection once and an unlock leaves no field", function()
		local state, data = rig()
		t.expect(#state.schemas.LockCritters == CritterShelf.BATCH + 1, "flag and a fixed batch")
		state.handlers.LockCritters("p", data, true, "i2", "i3", "zz")
		state.handlers.LockCritters("p", data, true, "i2")
		local inv = data.inventory
		t.expect(inv.i2.locked and inv.i3.locked and state.syncs == 1, "a repeat is a no-op")
		t.expect(state.events[1] == "CritterLocked=2", tostring(state.events[1]))
		state.handlers.LockCritters("p", data, false, "i2", "zz")
		t.expect(inv.i2.locked == nil and state.syncs == 2, "unlocked, unknown ignored")
		t.expect(state.events[2] == "CritterLocked=0", tostring(state.events[2]))
	end)

	t.test("release takes only unequipped, unlocked, unoffered critters", function()
		local state, data = rig("i3")
		t.expect(#state.schemas.ReleaseCritters == CritterShelf.BATCH, "a fixed batch")
		data.inventory.i4.locked = true
		state.handlers.ReleaseCritters("p", data, "i1", "i2", "i3", "i4", nil, "i2")
		local inv = data.inventory
		t.expect(inv.i2 == nil and inv.i1 and inv.i3 and inv.i4, "only i2 goes")
		t.expect(state.events[1] == "CritterReleased=1" and state.syncs == 1, state.events[1])
		state.handlers.ReleaseCritters("p", data, "i1")
		t.expect(state.syncs == 1 and #state.events == 1, "nothing to release, no sync")
	end)
end
