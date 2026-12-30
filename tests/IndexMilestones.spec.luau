-- Index milestone buffs (#888) on the shipped Kite Rush spec: percent rungs scale with
-- the collectible count, so endless content keeps every rung reachable — +10% Breeze at
-- each, +1 critter slot at half and a full Index. kite-rush ships 58 collectibles, so
-- the rungs land at ceil(58*25%)=15, 29 and 58; a padded clone proves they scale.
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../games/kite-rush/Config")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")

-- A clone of the shipped config with a bigger pond; same milestone rows, so the rungs
-- under test scale with it (110 critters -> 28, 55, 110).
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
	t.test(
		"the shipped rows are the epic's split: Breeze at every rung, slots at 50%/100%",
		function()
			local ms = Config.collection.milestones
			t.expect(#ms == 3, "three rungs")
			t.expect(ms[1].pct == 25 and ms[1].breeze == 0.1 and ms[1].slots == nil, "25%: +10%")
			t.expect(
				ms[2].pct == 50 and ms[2].breeze == 0.1 and ms[2].slots == 1,
				"50%: +10% and +1 slot"
			)
			t.expect(
				ms[3].pct == 100 and ms[3].breeze == 0.1 and ms[3].slots == 1,
				"100%: +10% and +1 slot"
			)
		end
	)

	t.test("every rung is reachable: at <= the collectible total", function()
		for _, m in Config.collection.milestones do
			local at = Rules.milestoneAt(Config, m)
			t.expect(
				at >= 1 and at <= #Config.collection.collectibles,
				`rung lands at {at} of {#Config.collection.collectibles}`
			)
		end
		-- Absolute `at` rungs stay supported for specs that want them.
		t.expect(Rules.milestoneAt(Config, { at = 7 }) == 7, "at still works")
	end)

	t.test("Breeze and slot steps land at 15, 29 and 58 indexed critters", function()
		local function breeze(n)
			return Rules.indexBreeze(Config, fill(Config, n))
		end
		t.expect(breeze(0) == 0 and breeze(14) == 0, "none below the first rung")
		t.expect(breeze(15) == 0.1, "+10% at 15")
		t.expect(breeze(28) == 0.1, "still one step at 28")
		t.expect(math.abs(breeze(29) - 0.2) < 1e-9, "+10% and a slot at 29")
		t.expect(math.abs(breeze(57) - 0.2) < 1e-9, "two rungs through 57")
		t.expect(math.abs(breeze(58) - 0.3) < 1e-9, "the full Index pays all three")
		local ms = Rules.indexMilestones(Config, fill(Config, 29))
		t.expect(
			ms[1].at == 15 and ms[2].at == 29 and ms[3].at == 58,
			`the card shows the computed rungs (got {ms[1].at}/{ms[2].at}/{ms[3].at})`
		)
		t.expect(ms[1].hit and ms[2].hit and not ms[3].hit, "two rungs hit at 29")
		local stack = Rules.stack(Config, fill(Config, 29), {}, 0)
		t.expect(
			math.abs(stack.index[1] - 0.2) < 1e-9,
			`the stack's index group pays it, got {stack.index[1]}`
		)
	end)

	t.test("the rungs scale with the pond: a 110-critter clone lands at 28/55/110", function()
		local config = bigConfig()
		local ms = Rules.indexMilestones(config, fill(config, 28))
		t.expect(
			ms[1].at == 28 and ms[2].at == 55 and ms[3].at == 110,
			`scaled rungs (got {ms[1].at}/{ms[2].at}/{ms[3].at})`
		)
		t.expect(ms[1].hit and not ms[2].hit, "only the first rung hit at 28")
	end)

	t.test("the 50% rung's slot takes the base+1th critter, the 100% rung's the next", function()
		local inventory = Inventory.new({
			collection = Collectibles.new(Config.collection),
			capacity = Config.inventory.capacity,
			-- The server's slot function (init.server.luau): base + rebirth + pass + index.
			slots = function(data)
				return Rules.equipSlots(Config, 0, 0, Rules.indexSlots(Config, data))
			end,
		})
		local data = fill(Config, 28)
		t.expect(Rules.indexSlots(Config, data) == 0, "no slot before 29")
		for i = 1, Config.inventory.slots do
			t.expect(inventory:setEquipped(data, `u{i}`, true), `slot {i} equips`)
		end
		local extra = `u{Config.inventory.slots + 1}`
		t.expect(not inventory:setEquipped(data, extra, true), "at 28 the base slots cap")
		data.inventory.u29 = { id = Config.collection.collectibles[29].id }
		t.expect(inventory:setEquipped(data, extra, true), "at 29 the slot opens")
		for i = 30, 58 do
			data.inventory[`u{i}`] = { id = Config.collection.collectibles[i].id }
		end
		t.expect(Rules.indexSlots(Config, data) == 2, "a full Index holds two slots")
	end)

	t.test("a save that earned more slots under older rungs keeps them (#888)", function()
		local data = fill(Config, 15)
		data.indexSlotsPeak = 3 -- granted by the pre-rework rows at 25+ indexed
		t.expect(Rules.indexSlots(Config, data) == 3, "the peak survives a lower derive")
		-- And the peak is persisted for later ticks.
		t.expect(data.indexSlotsPeak == 3, "still recorded")
	end)

	t.test("the Index card reads each rung's own reward", function()
		local breeze = Rules.indexMilestoneLine(Config, Config.collection.milestones[1], 15)
		t.expect(breeze == "Index 15/15: +10% Breeze", breeze)
		local slot = Rules.indexMilestoneLine(Config, Config.collection.milestones[3], 57)
		t.expect(slot == "Index 57/58: +10% Breeze · +1 critter slot", slot)
	end)
end
