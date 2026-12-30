-- Index milestone buffs (#888) on the shipped Kite Rush spec: +10% Breeze at 25 and 50
-- distinct critters indexed, +1 critter slot at 100. The thresholds are scripted against
-- the real `collection.milestones` rows; kite-rush ships 58 collectibles (and a
-- 50-critter inventory), so the 100-entry rung is exercised on a clone padded with
-- synthetic critters — same rows, bigger pond.
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../games/kite-rush/Config")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")

-- A clone of the shipped config with enough critters to index 100; the milestone rows
-- are untouched, so the thresholds under test are the real ones.
local function bigConfig()
	local config = table.clone(Config)
	config.collection = table.clone(Config.collection)
	local items = table.clone(Config.collection.collectibles)
	for i = #items + 1, 110 do
		table.insert(
			items,
			{ id = `index_pad_{i}`, name = `Pad {i}`, rarity = "Common", value = 1 }
		)
	end
	config.collection.collectibles = items
	return config
end

-- A scripted session's held critters: the first `n` distinct ids of the collection.
local function fill(config, n)
	local data = Rules.defaults(config)
	for i = 1, n do
		data.inventory[`u{i}`] = { id = config.collection.collectibles[i].id }
	end
	return data
end

return function(t)
	t.test("the shipped rows are the epic's split: Breeze at 25/50, a slot at 100", function()
		local ms = Config.collection.milestones
		t.expect(#ms == 3, "three rungs")
		t.expect(ms[1].at == 25 and ms[1].breeze == 0.1 and ms[1].slots == nil, "25: +10%")
		t.expect(ms[2].at == 50 and ms[2].breeze == 0.1 and ms[2].slots == nil, "50: +10%")
		t.expect(ms[3].at == 100 and ms[3].slots == 1 and ms[3].breeze == nil, "100: +1 slot")
	end)

	t.test("Breeze steps exactly at 25 and 50 indexed critters, never below", function()
		local config = bigConfig()
		local function breeze(n)
			return Rules.indexBreeze(config, fill(config, n))
		end
		t.expect(breeze(0) == 0 and breeze(1) == 0 and breeze(24) == 0, "none below 25")
		t.expect(breeze(25) == 0.1, "+10% at 25")
		t.expect(breeze(49) == 0.1, "still one step at 49")
		t.expect(math.abs(breeze(50) - 0.2) < 1e-9, "+10% more at 50")
		t.expect(math.abs(breeze(99) - 0.2) < 1e-9 and math.abs(breeze(110) - 0.2) < 1e-9)
		local ms = Rules.indexMilestones(config, fill(config, 50))
		t.expect(ms[1].hit and ms[2].hit and not ms[3].hit, "two rungs hit at 50")
		local stack = Rules.stack(config, fill(config, 50), {}, 0)
		t.expect(
			math.abs(stack.index[1] - 0.2) < 1e-9,
			`the stack's index group pays it, got {stack.index[1]}`
		)
	end)

	t.test("the 100th indexed critter opens one more equip slot", function()
		local config = bigConfig()
		local inventory = Inventory.new({
			collection = Collectibles.new(config.collection),
			capacity = config.inventory.capacity,
			-- The server's slot function (init.server.luau): base + rebirth + pass + index.
			slots = function(data)
				return Rules.equipSlots(config, 0, 0, Rules.indexSlots(config, data))
			end,
		})
		local data = fill(config, 99)
		t.expect(Rules.indexSlots(config, data) == 0, "no slot before 100")
		for i = 1, Config.inventory.slots do
			t.expect(inventory:setEquipped(data, `u{i}`, true), `slot {i} equips`)
		end
		local nextUid = `u{Config.inventory.slots + 1}`
		t.expect(
			not inventory:setEquipped(data, nextUid, true),
			"at 99 the base slots are still the cap"
		)
		data.inventory.u100 = { id = config.collection.collectibles[100].id }
		t.expect(Rules.indexCount(config, data) == 100, "the index is full")
		t.expect(
			inventory:setEquipped(data, nextUid, true),
			"at 100 the milestone's slot takes the extra critter"
		)
	end)

	t.test("the Index card reads each rung's own reward", function()
		local breeze = Rules.indexMilestoneLine(Config, Config.collection.milestones[1], 25)
		t.expect(breeze == "Index 25/25: +10% Breeze", breeze)
		local slot = Rules.indexMilestoneLine(Config, Config.collection.milestones[3], 99)
		t.expect(slot == "Index 99/100: +1 critter slot", slot)
	end)
end
