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
		data.inventory[c].power = 2 -- an item's own power (an event critter, #981) wins
		t.expect(table.find(inventory:bonuses(data), 2) ~= nil, "stored power")
	end)

	t.test(
		"an equipped id this build doesn't know counts nothing (a newer build's save, #888)",
		function()
			local inventory = Inventory.new({ collection = collection, capacity = 10, slots = 2 })
			local data = {
				inventory = {
					x1 = { id = "future_kite", equipped = true },
					x2 = { id = "pebble_pup", equipped = true },
				},
			}
			local list = inventory:bonuses(data)
			t.expect(#list == 1 and list[1] == 0.25, "the unknown one adds nothing, nothing fails")
		end
	)

	t.test("slots may be a function of the save, for rebirth perk slots (#976)", function()
		local inventory = Inventory.new({
			collection = collection,
			capacity = 10,
			slots = function(data)
				return 1 + (data.bonus or 0)
			end,
		})
		local data = {}
		local a, b = inventory:add(data, "pebble_pup"), inventory:add(data, "moss_mole")
		t.expect(inventory:setEquipped(data, a, true))
		t.expect(not inventory:setEquipped(data, b, true), "one base slot")
		data.bonus = 1
		t.expect(inventory:setEquipped(data, b, true), "a perk slot opened")
	end)
end
