local Collectibles = require("../packages/framework/src/Collectibles")
local Inventory = require("../packages/framework/src/Inventory")
local Multipliers = require("../packages/framework/src/Multipliers")

local collection = Collectibles.new({
	rarities = { { name = "Common", weight = 1 } },
	collectibles = {
		{ id = "pebble_pup", name = "Pebble Pup", rarity = "Common", value = 1, bonus = 0.25 },
		{ id = "moss_mole", name = "Moss Mole", rarity = "Common", value = 1 },
	},
})

return function(t)
	t.test("adds with server uids up to capacity", function()
		local inventory = Inventory.new({ collection = collection, capacity = 2, slots = 1 })
		local data = {}
		local a = inventory:add(data, "pebble_pup")
		local b = inventory:add(data, "pebble_pup")
		t.expect(a == "i1" and b == "i2" and inventory:count(data) == 2)
		local none, reason = inventory:add(data, "moss_mole")
		t.expect(none == nil and reason == "inventory full")
		t.expect(inventory:add({}, "dragon") == nil, "unknown id")
		inventory:remove(data, a)
		t.expect(inventory:add(data, "moss_mole") == "i3", "uids are never reused")
	end)

	t.test("equip slots are limited and bonuses feed the multiplier stack", function()
		local inventory = Inventory.new({ collection = collection, capacity = 10, slots = 2 })
		local data = {}
		local a, b, c =
			inventory:add(data, "pebble_pup"),
			inventory:add(data, "pebble_pup"),
			inventory:add(data, "moss_mole")
		t.expect(inventory:setEquipped(data, a, true) and inventory:setEquipped(data, b, true))
		t.expect(not inventory:setEquipped(data, c, true), "slots full")
		t.expect(inventory:setEquipped(data, a, true), "re-equipping is fine")
		t.expect(not inventory:setEquipped(data, "i99", true), "not owned")
		t.expect(Multipliers.total({ pet = inventory:bonuses(data) }) == 1.5)
		inventory:remove(data, a)
		t.expect(
			inventory:setEquipped(data, c, true) and #inventory:equipped(data) == 2,
			"slot freed"
		)
	end)

	t.test("slots may be a per-save count (#976's +1 critter slot perk)", function()
		local inventory = Inventory.new({
			collection = collection,
			capacity = 10,
			slots = function(data)
				return 1 + (data.bonusSlots or 0)
			end,
		})
		local data = {}
		local a, b = inventory:add(data, "pebble_pup"), inventory:add(data, "moss_mole")
		t.expect(inventory:setEquipped(data, a, true))
		t.expect(not inventory:setEquipped(data, b, true), "one slot until the perk lands")
		data.bonusSlots = 1
		t.expect(inventory:setEquipped(data, b, true), "the perk's slot frees up live")
	end)
end
