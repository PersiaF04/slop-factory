-- Per-zone eggs and rebirth-gated zones in the simulator template (#793).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/simulator/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Engine = require("../tools/sim/engine")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

-- The sample config with an egg in its second zone that holds a Mythic, and its third zone gated
-- at two rebirths.
local function zoned(): any
	local config = serde.decode("json", serde.encode("json", Config))
	config.zones[2].egg = { name = "Cliff Egg", cost = 4000 }
	config.zones[3].rebirths = 2
	table.insert(config.collection.rarities, { name = "Mythic", weight = 0.5 })
	local items = config.collection.collectibles
	table.insert(
		items,
		{ id = "a", name = "A", rarity = "Common", value = 1, bonus = 2.5, zone = "cliffs" }
	)
	table.insert(
		items,
		{ id = "m", name = "M", rarity = "Mythic", value = 1, bonus = 5, zone = "cliffs" }
	)
	return config
end

return function(t)
	t.test("a spec without zone eggs keeps one egg that hatches everything", function()
		local eggs = Rules.eggs(Config)
		t.expect(#eggs == 1 and eggs[1].id == "meadow" and eggs[1].name == Config.egg.name)
		t.expect(eggs[1].cost == Config.egg.cost and eggs[1].currency == Config.egg.currency)
		t.expect(
			Rules.eggFor(Config, "peak").id == "meadow",
			"every zone falls back to the first egg"
		)
		local pool = Rules.eggPool(Config, "meadow")
		t.expect(#pool.collectibles == #Config.collection.collectibles)
		t.expect(#pool.rarities == #Config.collection.rarities)
		local sources = Rules.rollSources(Config)
		t.expect(#sources == 2 and sources[1].rarities[1].name == "Common")
		t.expect(sources[2].name == "Daily Spin" and not sources[2].paid, "the wheel rolls")
		for _, item in Rules.pityPool(Config).collectibles do
			t.expect(item.rarity ~= "Common", item.id)
		end
	end)

	t.test("each zone egg hatches its own pets, and a Mythic shows only where it lives", function()
		local config = zoned()
		local eggs = Rules.eggs(config)
		t.expect(#eggs == 2 and eggs[2].id == "cliffs" and eggs[2].currency == "Breeze")
		t.expect(Rules.eggFor(config, "meadow").id == "meadow")
		t.expect(Rules.eggFor(config, "peak").id == "cliffs", "no egg in peak: the one below")
		local meadow, cliffs = Rules.eggPool(config, "meadow"), Rules.eggPool(config, "cliffs")
		t.expect(#meadow.collectibles == 4 and #meadow.rarities == 3, "no Mythic in meadow")
		t.expect(#cliffs.collectibles == 2 and cliffs.rarities[2].name == "Mythic")
		Collectibles.new(meadow)
		Collectibles.new(cliffs)
		local sources = Rules.rollSources(config)
		t.expect(#sources == 3 and sources[2].name == "Cliff Egg" and #sources[2].rarities == 2)
		t.expect(sources[3].name == "Daily Spin", "the wheel is the last source")
		local pity = Rules.pityPool(config, "cliffs")
		t.expect(#pity.collectibles == 1 and pity.collectibles[1].id == "m")
	end)

	t.test("the egg in reach follows open zones, the goal rail and the wow reveal", function()
		local config = zoned()
		local closed = function(_zoneId: string)
			return false
		end
		t.expect(Rules.eggFor(config, "peak", closed).id == "meadow", "cliffs still locked")
		t.expect(Rules.eggFor(config, "peak", function(id)
			return id == "cliffs"
		end).id == "cliffs")
		local seen = { balance = 2000, rebirths = 0, unlocked = {}, pets = {}, hatched = 0 }
		seen.egg = Rules.eggFor(config, "cliffs")
		local goal = Rules.goals(config, seen)[2]
		t.expect(goal.text == "Hatch a Cliff Egg" and goal.progress == 0.5, goal.text)
		local feel = Rules.hatchFeel(config, {}, { u1 = { id = "thunder_ray" }, u2 = { id = "m" } })
		table.sort(feel, function(a, b)
			return a.uid < b.uid
		end)
		t.expect(feel[1].kind == "wow", "Legendary is still the meadow egg's rarest")
		t.expect(feel[2].kind == "wow", "and Mythic the cliff egg's")
	end)

	t.test("an egg with nothing rarer than its commonest pets promises no pity", function()
		local config = serde.decode("json", serde.encode("json", Config))
		config.zones[2].egg = { name = "Cliff Egg", cost = 4000 }
		for _, item in config.collection.collectibles do
			item.zone = if item.rarity == "Common" then nil else "cliffs"
		end
		local meadow = Rules.pityPool(config, "meadow")
		t.expect(#meadow.rarities == 0 and #meadow.collectibles == 0, "no pity pool to roll")
		local server = fs.readFile("templates/simulator/src/server/HatchServer.luau")
		t.expect(string.find(server, "if #pity.rarities > 0 then", 1, true), "server skips it")
		t.expect(#Rules.pityPool(config, "cliffs").collectibles == 1, "Legendary above its Rare")
	end)

	t.test("each egg keeps its own pity run, counted against its own commonest rarity", function()
		local config = serde.decode("json", serde.encode("json", Config))
		config.zones[2].egg = { name = "Cliff Egg", cost = 4000 }
		for _, item in config.collection.collectibles do
			item.zone = if item.rarity == "Common" then nil else "cliffs"
		end
		local data = Rules.defaults(config)
		for _ = 1, 9 do
			Rules.afterRoll(config, data, "Common", "meadow")
		end
		t.expect(Rules.pityLeft(data, config, "meadow") == 1, "meadow pity is due")
		t.expect(Rules.pityLeft(data, config, "cliffs") == Rules.PITY_AFTER, "cliffs has its own")
		Rules.afterRoll(config, data, "Rare", "cliffs") -- Rare is the cliff egg's commonest
		t.expect(Rules.pityLeft(data, config, "cliffs") == Rules.PITY_AFTER - 1, "a miss there")
		t.expect(Rules.pityLeft(data, config, "meadow") == 1, "and meadow keeps its run")
		local pity = Rules.pityPool(config, "cliffs")
		t.expect(#pity.rarities == 1 and pity.rarities[1].name == "Legendary", "Rare is no pity")
		Rules.afterRoll(config, data, "Legendary", "cliffs")
		t.expect(Rules.pityLeft(data, config, "cliffs") == Rules.PITY_AFTER, "a rarer pet resets")
		t.expect(data.eggDry == 9 and Rules.pityLeft(data) == 1, "the first egg keeps eggDry")
	end)

	t.test("a full inventory lets go of its cheapest spare duplicate, never a last copy", function()
		local economy = Economy.new(Config.currencies)
		local collection = Collectibles.new(Config.collection)
		local inventory = Inventory.new({ collection = collection, capacity = 4, slots = 1 })
		local data = Rules.defaults(Config)
		data.currencies.Breeze, data.nextUid = 10000, 4
		data.inventory = {
			i1 = { id = "gale_moth", equipped = true },
			i2 = { id = "gale_moth", equipped = false },
			i3 = { id = "puff_sprite", equipped = false },
			i4 = { id = "puff_sprite", equipped = false },
		}
		local function busy(uid: string): boolean
			return uid == "i3" -- offered in an open trade
		end
		-- i3 is leaving in a trade, so i4 is the Puff Sprite kept; the gale moth i2 is the spare
		t.expect(Rules.spare(Config, data, busy) == "i2", "the spare copy not needed after a trade")
		local uid = Rules.hatch(Config, economy, inventory, "p", data, function()
			return "thunder_ray"
		end, nil, busy)
		t.expect(
			uid and data.inventory.i2 == nil and data.inventory.i3 and data.inventory.i4,
			"i2 went"
		)
		data.inventory.i3 = nil -- now one of each pet: nothing spare
		data.inventory.i9 = { id = "leaf_glider", equipped = false }
		local before = data.currencies.Breeze
		local none, why = Rules.hatch(Config, economy, inventory, "p", data, function()
			return "puff_sprite"
		end)
		t.expect(not none and why == "inventory full" and data.currencies.Breeze == before, why)
	end)

	t.test(
		"a hatch never undoes a trade: offered copies don't count, pending swaps wait",
		function()
			local economy = Economy.new(Config.currencies)
			local collection = Collectibles.new(Config.collection)
			local inventory = Inventory.new({ collection = collection, capacity = 3, slots = 1 })
			local data = Rules.defaults(Config)
			data.currencies.Breeze, data.nextUid = 10000, 3
			data.inventory = {
				i1 = { id = "puff_sprite", equipped = false },
				i2 = { id = "puff_sprite", equipped = false },
				i3 = { id = "gale_moth", equipped = true },
			}
			local function offered(uid: string): boolean
				return uid == "i1"
			end
			t.expect(Rules.spare(Config, data, offered) == nil, "i2 is the copy kept once i1 goes")
			data.pendingTrades = { t1 = { give = { "i1" }, get = { "leaf_glider" } } }
			local uid, why = Rules.hatch(Config, economy, inventory, "p", data, function()
				return "thunder_ray"
			end)
			t.expect(
				not uid and why == "trade in progress" and data.currencies.Breeze == 10000,
				why
			)
			t.expect(data.inventory.i1 and data.inventory.i2, "both copies still there")
		end
	)

	t.test("a rebirth gate shows on the goal rail and rebirth keeps the zone", function()
		local config = zoned()
		local seen = { balance = 1e9, rebirths = 1, unlocked = { cliffs = true }, pets = {} }
		seen.hatched = 0
		local goal = Rules.goals(config, seen)[3]
		t.expect(goal.text == "Storm Peak: 2 rebirths" and goal.progress == 0.5, goal.text)
		seen.rebirths = 2
		t.expect(Rules.goals(config, seen)[3].text == "Unlock Storm Peak")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local rebirth = string.match(server, 'remote%("Rebirth".-\nend%)')
		t.expect(rebirth and not string.find(rebirth, "zoneOf", 1, true), "rebirth keeps the zone")
	end)

	t.test("a rebirth-gated zone waits for its rebirths, then spends once", function()
		local config, economy = zoned(), Economy.new(Config.currencies)
		local data = Rules.defaults(config)
		data.currencies.Breeze, data.rebirths = 1e6, 1
		local ok, why = Rules.unlockZone(config, economy, "p", data, "peak")
		t.expect(not ok and why == "Needs 2 rebirths" and data.currencies.Breeze == 1e6, why)
		data.rebirths = 2
		t.expect(Rules.unlockZone(config, economy, "p", data, "peak"))
		t.expect(data.currencies.Breeze == 1e6 - config.zones[3].cost)
	end)

	t.test("the economy sim hatches each zone's egg once open and waits for gated zones", function()
		local config = zoned()
		local report = Engine.run(Sim.MODELS.simulator, config, Sim.RULES, 3)
		local at = {}
		for _, unlock in report.unlocks do
			at[unlock.goal] = at[unlock.goal] or unlock.at
		end
		t.expect(at["Cliff Egg"] and at["Cliff Egg"] >= at["zone cliffs"], "hatched once open")
		local hatches = 0
		for _, unlock in report.unlocks do
			hatches += if unlock.goal == "Cliff Egg" then 1 else 0
		end
		t.expect(hatches < 50, `a 1-in-151 Mythic is no reason to hatch forever: {hatches}`)
		t.expect(at["zone peak"] and at["zone peak"] > at["rebirth 2"], "peak waits for rebirth 2")
		local rows = Sim.zones(report)
		t.expect(rows[1].zone == "cliffs" and rows[2].zone == "peak" and rows[1].day == 1)
		t.expect(rows[2].at == at["zone peak"])
	end)

	t.test("the sim draws rarity and pet apart, so every pet in a tier can drop", function()
		local config = zoned()
		config.collection.rarities =
			{ { name = "Common", weight = 99 }, { name = "Mythic", weight = 1 } }
		local items = { { id = "c", name = "C", rarity = "Common", value = 1, bonus = 0.1 } }
		for _, bonus in { 4, 5 } do
			table.insert(
				items,
				{ id = `m{bonus}`, name = "M", rarity = "Mythic", value = 1, bonus = bonus }
			)
		end
		config.collection.collectibles, config.zones[2].egg = items, nil
		local roll, seen = Sim.MODELS.simulator.start(config, Sim.RULES.player).rolls.meadow, {}
		for _ = 1, 3000 do
			seen[roll()] = true
		end
		t.expect(seen[4] and seen[5], "a shared draw always gave the same Mythic")
	end)

	t.test("scaling every weight up keeps the sim's odds (no draw-range modulo)", function()
		local config = zoned()
		config.collection.rarities =
			{ { name = "Common", weight = 32762 }, { name = "Rare", weight = 400 } }
		config.collection.collectibles = {
			{ id = "c", name = "C", rarity = "Common", value = 1, bonus = 0.1 },
			{ id = "r", name = "R", rarity = "Rare", value = 1, bonus = 1 },
		}
		config.zones[2].egg = nil
		local roll, rares = Sim.MODELS.simulator.start(config, Sim.RULES.player).rolls.meadow, 0
		for _ = 1, 5000 do
			rares += if roll() == 1 then 1 else 0
		end
		t.expect(rares > 25 and rares < 100, `a 1.2% Rare dropped {rares} times in 5000`)
	end)

	t.test("a pet under 1% odds of its own is no hatch goal, even in a shared tier", function()
		local config = zoned()
		config.collection.rarities =
			{ { name = "Common", weight = 197 }, { name = "Rare", weight = 3 } }
		config.collection.collectibles = {
			{ id = "c", name = "C", rarity = "Common", value = 1, bonus = 0.1 },
			{ id = "r1", name = "R1", rarity = "Rare", value = 1, bonus = 1 },
			{ id = "r2", name = "R2", rarity = "Rare", value = 1, bonus = 2 },
		}
		config.zones[2].egg = nil
		local model = Sim.MODELS.simulator
		local state = model.start(config, Sim.RULES.player)
		state.pets = { 0.5, 0.5, 0.5 } -- a full team only a Rare beats (0.75% each)
		for _, goal in model.goals(state) do
			t.expect(goal.name ~= config.egg.name, "the egg is a lottery here")
		end
	end)

	t.test("the factory checks every egg hatches and every pet's zone sells one", function()
		local text = fs.readFile("games/kite-rush/spec.yaml")
		local function errors(change: (any) -> ()): string
			local spec = serde.decode("yaml", text)
			change(spec)
			return table.concat(
				select(2, Spec.parse(serde.encode("yaml", spec), "simulator")),
				"\n"
			)
		end
		t.expect(errors(function() end) == "", "kite-rush is valid")
		local empty = errors(function(spec)
			spec.zones[2].egg = { name = "Cliff Egg", cost = 4000 }
			local kept = {}
			for _, item in spec.collection.collectibles do
				if item.zone ~= "cliffs" then
					table.insert(kept, item)
				end
			end
			spec.collection.collectibles = kept
		end)
		t.expect(
			string.find(empty, "zones.cliffs.egg: no collectible has zone cliffs", 1, true),
			empty
		)
		local stray = errors(function(spec)
			spec.collection.collectibles[1].zone = "nowhere"
		end)
		local want = "collection.collectibles[1].zone: nowhere is not a zone with an egg"
		t.expect(string.find(stray, want, 1, true), stray)
		local broken = errors(function(spec)
			spec.collection.collectibles[1].rarity = nil
		end)
		t.expect(string.find(broken, "^collection: ") ~= nil, broken)
		local gated = errors(function(spec)
			spec.zones[3].rebirths = -1
		end)
		t.expect(string.find(gated, "zones[3].rebirths", 1, true), gated)
	end)
end
