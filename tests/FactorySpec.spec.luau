local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local CollectorConfig = require("../templates/collector/src/shared/Config")
local Generate = require("../tools/factory/generate")
local Quests = require("../packages/framework/src/Quests")
local GrowConfig = require("../templates/grow/src/shared/Config")
local RaiseConfig = require("../templates/raise/src/shared/Config")
local RngConfig = require("../templates/rng/src/shared/Config")
local RpgConfig = require("../templates/rpg/src/shared/Config")
local SamplePromo = require("./SamplePromo")
local Spec = require("../tools/factory/spec")
local TameConfig = require("../templates/tame/src/shared/Config")
local TycoonConfig = require("../templates/tycoon/src/shared/Config")
local Workshop = require("../templates/simulator/src/shared/Workshop")

local SAMPLE = fs.readFile("games/kite-rush/spec.yaml")

local function errorsFor(from: string, to: string)
	local text = string.gsub(SAMPLE, from, to, 1)
	local spec, errors = Spec.parse(text, "simulator")
	return spec, table.concat(errors, "\n")
end

return function(t)
	t.test("the sample spec is valid", function()
		local spec, errors = Spec.parse(SAMPLE, "simulator")
		t.expect(spec ~= nil and #errors == 0, table.concat(errors, "\n"))
		t.expect(spec.slug == "kite-rush" and #spec.zones == 14 and spec.train.cooldown == 0.2)
		local quests = spec.quests -- #849: at least 12 daily and 8 weekly templates
		t.expect(#quests.daily.pool >= 12 and #quests.weekly.pool >= 8, "Kite Rush quest pools")
	end)

	t.test("a quests: block parses, and its schema kinds are Quests.KINDS (#849)", function()
		local schema =
			serde.decode("json", fs.readFile("tools/factory/schemas/simulator.schema.json"))
		local item = schema.properties.quests.properties.daily.properties.pool.items
		t.expect(table.concat(item.properties.kind.enum, ",") == table.concat(Quests.KINDS, ","))
		local function quest(id: string, kind: string, currency: string): any
			return { id = id, kind = kind, goal = 5, reward = { currency = currency, amount = 10 } }
		end
		local function parse(kind: string, currency: string): string
			local spec = serde.decode("yaml", SAMPLE)
			spec.quests = {
				daily = { picks = 1, pool = { quest("d1", kind, currency) } },
				weekly = { picks = 1, pool = { quest("w1", "rebirth", "Breeze") } },
			}
			return table.concat(
				select(2, Spec.parse(serde.encode("yaml", spec), "simulator")),
				"; "
			)
		end
		t.expect(parse("train", "Breeze") == "", parse("train", "Breeze"))
		t.expect(string.find(parse("fly", "Breeze"), "quests.daily.pool[1].kind", 1, true) ~= nil)
		local unknown = parse("train", "Coins")
		t.expect(string.find(unknown, "quests.daily.pool[1].reward", 1, true) ~= nil, unknown)
	end)

	t.test("publish.afkPlaceId is optional but typed (#972)", function()
		local schema =
			serde.decode("json", fs.readFile("tools/factory/schemas/simulator.schema.json"))
		local publish = schema.properties.publish
		t.expect(publish.properties.afkPlaceId.type == "integer")
		t.expect(not table.find(publish.required, "afkPlaceId"), "absent means AFK mode off")
		-- The shipped spec carries none, and a spec that adds one still validates.
		local spec = serde.decode("yaml", SAMPLE)
		spec.publish.afkPlaceId = 123456789
		local _, errors = Spec.parse(serde.encode("yaml", spec), "simulator")
		t.expect(#errors == 0, table.concat(errors, "; "))
	end)

	t.test("publish.eventPlaceIds keys name an events place, 0 for none yet (#1017)", function()
		local kite = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
		local function errorsWith(ids: any): string
			kite.publish.eventPlaceIds = ids
			return table.concat(
				select(2, Spec.parse(serde.encode("yaml", kite), "simulator")),
				"; "
			)
		end
		t.expect(errorsWith(nil) == "", errorsWith(nil)) -- the shipped spec: dune left out
		t.expect(errorsWith({ dune = 0 }) == "", "0 = the place is not created yet")
		t.expect(errorsWith({ dune = 123456789 }) == "")
		t.expect(string.find(errorsWith({ moon = 1 }), "eventPlaceIds.moon", 1, true) ~= nil)
		t.expect(string.find(errorsWith({ dune = 1.5 }), "whole place id", 1, true) ~= nil)
		kite.publish.eventPlaceIds = nil
		local function eventErrors(change: (any) -> ()): string
			local copy = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
			copy.publish.eventPlaceIds = nil
			change(copy.events[1])
			return table.concat(
				select(2, Spec.parse(serde.encode("yaml", copy), "simulator")),
				"; "
			)
		end
		local live = eventErrors(function(e)
			e.place = "live" -- would shadow the live place's publish target
		end)
		t.expect(string.find(live, "live is a publish target", 1, true) ~= nil, live)
		local twice = eventErrors(function(e)
			e.egg.critters[2].id = "storm_frog" -- already the Tempest's
		end)
		t.expect(string.find(twice, "storm_frog is already in event", 1, true) ~= nil, twice)
		local pet = eventErrors(function(e)
			e.egg.critters[1].id = kite.collection.collectibles[1].id
		end)
		t.expect(string.find(pet, "is already in collection", 1, true) ~= nil, pet)
		kite.events[1].currency = "Sand"
		local _, errors = Spec.parse(serde.encode("yaml", kite), "simulator")
		t.expect(string.find(table.concat(errors, ";"), "events[1].currency", 1, true) ~= nil)
	end)

	t.test("streaming rides the spec into the place's Workspace (#1569)", function()
		local kite = serde.decode("yaml", SAMPLE)
		t.expect(
			kite.streaming.targetRadius == 1024
				and kite.streaming.minRadius == 256
				and kite.streaming.behavior == "Improved"
				and kite.streaming.integrity == "MinimumRadiusPause"
				and kite.streaming.mode == nil,
			"the shipped spec pins the #1569 window, behavior and integrity, no Workspace-wide mode"
		)
		local function projectOf(s: any): string
			return Generate.files("simulator", s, "games/kite-rush/spec.yaml")["default.project.json"]
		end
		local project = projectOf(kite)
		t.expect(
			string.find(project, '"StreamingTargetRadius": 1024', 1, true) ~= nil
				and string.find(project, '"StreamingMinRadius": 256', 1, true) ~= nil
				and string.find(project, '"ModelStreamingBehavior": "Improved"', 1, true) ~= nil
				and string.find(project, '"StreamingIntegrityMode": "MinimumRadiusPause"', 1, true) ~= nil
				and not string.find(project, "ModelStreamingMode", 1, true),
			"the window, behavior and integrity are written to Workspace"
		)
		-- KiteRushMap is one Model holding the whole quilt: Workspace-wide Atomic would at
		-- best do nothing and at worst stream the entire map as one unit.
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		t.expect(map:IsA("Model") and #map:GetDescendants() > 10000, "the map is one big Model")
		kite.streaming.mode = "Atomic"
		t.expect(
			string.find(projectOf(kite), '"ModelStreamingMode": "Atomic"', 1, true) ~= nil,
			"a game that names a mode still gets it"
		)
		kite.streaming.mode = nil
		kite.streaming = nil
		t.expect(
			not string.find(projectOf(kite), "StreamingTargetRadius", 1, true),
			"absent streaming keeps engine defaults"
		)
		kite.streaming = { targetRadius = 128, minRadius = 256 }
		local errors =
			table.concat(select(2, Spec.parse(serde.encode("yaml", kite), "simulator")), "; ")
		t.expect(string.find(errors, "streaming.minRadius", 1, true) ~= nil, errors)
		kite.streaming = { mode = "Blob" }
		errors = table.concat(select(2, Spec.parse(serde.encode("yaml", kite), "simulator")), "; ")
		t.expect(string.find(errors, "streaming.mode", 1, true) ~= nil, errors)
		kite.streaming = { behavior = "Blob" }
		errors = table.concat(select(2, Spec.parse(serde.encode("yaml", kite), "simulator")), "; ")
		t.expect(string.find(errors, "streaming.behavior", 1, true) ~= nil, errors)
		kite.streaming = { integrity = "Blob" }
		errors = table.concat(select(2, Spec.parse(serde.encode("yaml", kite), "simulator")), "; ")
		t.expect(string.find(errors, "streaming.integrity", 1, true) ~= nil, errors)
	end)

	t.test("a workshop: block parses, and its schema slots are Workshop.SLOTS (#852)", function()
		local schema =
			serde.decode("json", fs.readFile("tools/factory/schemas/simulator.schema.json"))
		local item = schema.properties.workshop.properties.parts.items
		t.expect(table.concat(item.properties.slot.enum, ",") == table.concat(Workshop.SLOTS, ","))
		local function parse(rarity: string): string
			local spec, parts = serde.decode("yaml", SAMPLE), {}
			for _, slot in Workshop.SLOTS do
				local part = { id = slot, name = slot, slot = slot, rarity = rarity, bonus = 0.1 }
				table.insert(parts, part)
			end
			spec.workshop = { dropChance = 0.1, parts = parts }
			return table.concat(
				select(2, Spec.parse(serde.encode("yaml", spec), "simulator")),
				"; "
			)
		end
		t.expect(parse("Rare") == "", parse("Rare"))
		local unknown = parse("Shiny")
		t.expect(string.find(unknown, "workshop.parts[1].rarity", 1, true) ~= nil, unknown)
	end)

	t.test(
		"a journey: block parses, and a reward in an unknown currency is named (#852)",
		function()
			local function parse(currency: string): string
				local spec = serde.decode("yaml", SAMPLE)
				spec.journey = {
					nodes = 50,
					step = 20,
					growth = 1.05,
					points = { train = 1, hatch = 10 },
					rewards = {
						{ currency = currency, amount = 500 },
						{ boost = "luck", minutes = 5 },
					},
				}
				return table.concat(
					select(2, Spec.parse(serde.encode("yaml", spec), "simulator")),
					"; "
				)
			end
			t.expect(parse("Breeze") == "", parse("Breeze"))
			local unknown = parse("Gold")
			t.expect(string.find(unknown, "journey.rewards[1]", 1, true) ~= nil, unknown)
		end
	)

	t.test("a rings: block whose trails would overlap fails with the field (#852)", function()
		local spec = serde.decode("yaml", SAMPLE)
		t.expect(#select(2, Spec.parse(serde.encode("yaml", spec), "simulator")) == 0, "as shipped")
		spec.rings.open = spec.rings.every
		local errors =
			table.concat(select(2, Spec.parse(serde.encode("yaml", spec), "simulator")), "; ")
		t.expect(string.find(errors, "rings.open: must be under every", 1, true) ~= nil, errors)
	end)

	t.test("rebirth title rungs need a name and live under 100 (#888)", function()
		local function errorsWith(change: (any) -> ()): string
			local spec = serde.decode("yaml", SAMPLE)
			change(spec.rebirth.perks[13]) -- the Sky God rung
			return table.concat(
				select(2, Spec.parse(serde.encode("yaml", spec), "simulator")),
				"; "
			)
		end
		local unnamed = errorsWith(function(rung)
			rung.name = nil
		end)
		t.expect(string.find(unnamed, "rebirth.perks[13].name", 1, true) ~= nil, unnamed)
		local past100 = errorsWith(function(rung)
			rung.at = 120
		end)
		t.expect(string.find(past100, "rebirth.perks[13].at", 1, true) ~= nil, past100)
	end)

	t.test("a tangle: block whose window is under one swing fails with the field (#852)", function()
		local spec = serde.decode("yaml", SAMPLE)
		spec.tangle = { reach = 6, period = 2, window = 1, cooldown = 30, bonus = 5 }
		local errors =
			table.concat(select(2, Spec.parse(serde.encode("yaml", spec), "simulator")), "; ")
		t.expect(
			string.find(errors, "tangle.window: must be at least period", 1, true) ~= nil,
			errors
		)
	end)

	t.test("a bad dive: block fails with the field (#1167)", function()
		local spec = serde.decode("yaml", SAMPLE)
		spec.dive.from, spec.dive.flare.perfect = "nowhere", { 10, 75 }
		local errors =
			table.concat(select(2, Spec.parse(serde.encode("yaml", spec), "simulator")), "; ")
		t.expect(string.find(errors, "dive.from: unknown zone nowhere", 1, true) ~= nil, errors)
		t.expect(string.find(errors, "dive.flare: perfect must sit inside", 1, true) ~= nil, errors)
	end)

	t.test("invalid specs fail with the field name", function()
		for _, case in
			{
				{ "slug: kite%-rush", "slug: Kite Rush", "slug: has an invalid format" },
				{ 'primary: "#4dabf7"', "primary: blue", "theme.primary: has an invalid format" },
				{ "cost: 800,", "cost: -5,", "zones[2].cost: must be >= 0" },
				{ "base: 1", "base: one", "train.base: expected integer" },
				{
					"cost: 0, bonus",
					"cost: 10, bonus",
					"zones[1].cost: the first zone must be free",
				},
				{
					"currency: Breeze, cost: 200",
					"currency: Gold, cost: 200",
					"egg.currency: unknown currency Gold",
				},
				{ "rarity: Rare", "rarity: Epic", "collection: " },
				{ "currency: Gems, amount: 100", "currency: Gems, amount: 0", "monetization: " },
				{ "template: simulator", "template: racer", "template: must be one of simulator" },
				{ "slots: 3 }", "slots: 3, pets: 9 }", "inventory.pets: is not allowed" },
				{
					"uniqueMechanic: [^\n]+",
					"uniqueMechanic: Kites",
					"uniqueMechanic: must have at least 20 characters",
				},
			}
		do
			local spec, errors = errorsFor(case[1], case[2])
			t.expect(spec == nil and string.find(errors, case[3], 1, true), `{case[2]} -> {errors}`)
		end
	end)

	t.test("every template requires uniqueMechanic", function()
		for _, slug in fs.readDir("games") do
			if not fs.isFile(`games/{slug}/spec.yaml`) then
				continue -- e.g. games/_drafts
			end
			local text = fs.readFile(`games/{slug}/spec.yaml`)
			local template = string.match(text, "\ntemplate:%s*([%w_]+)")
			local _, errors =
				Spec.parse(string.gsub(text, "uniqueMechanic: [^\n]+\n", ""), template)
			t.expect(table.find(errors, "uniqueMechanic: is required"), `{slug} -> {errors[1]}`)
		end
	end)

	t.test("every spec carries a promo brief, checked field by field, never shipped", function()
		for _, slug in fs.readDir("games") do
			local text = fs.readFile(`games/{slug}/spec.yaml`)
			local template = string.match(text, "\ntemplate:%s*([%w_]+)") :: string
			local spec = serde.decode("yaml", text)
			spec.promo = nil
			local _, errors = Spec.parse(serde.encode("yaml", spec), template)
			t.expect(table.find(errors, "promo: is required"), `{slug} -> {errors[1]}`)
			spec.promo = { tone = "grim", hooks = { "short" }, moments = { { kind = "x" } } }
			local found =
				table.concat(select(2, Spec.parse(serde.encode("yaml", spec), template)), "; ")
			for _, want in
				{
					"promo.tone: must be one of",
					"promo.hooks: needs at least 3",
					"promo.moments[1].kind",
				}
			do
				t.expect(string.find(found, want, 1, true), `{slug}: {want} -> {found}`)
			end
			local config =
				Generate.files(template, (Spec.parse(text, template)), "spec.yaml")["Config.luau"]
			t.expect(not string.find(config, "promo", 1, true), `{slug} Config.luau ships promo`)
		end
	end)

	t.test("every spec carries a comedy brief with enough gags, never shipped", function()
		for _, slug in fs.readDir("games") do
			local text = fs.readFile(`games/{slug}/spec.yaml`)
			local template = string.match(text, "template:%s*([%w_]+)") :: string
			local spec = serde.decode("yaml", text)
			spec.comedy = nil
			local _, errors = Spec.parse(serde.encode("yaml", spec), template)
			t.expect(table.find(errors, "comedy: is required"), `{slug} -> {errors[1]}`)
			spec.comedy = {
				premise = "Too short",
				cast = { { who = "A" } },
				gags = { "one gag" },
				fails = {},
			}
			local found =
				table.concat(select(2, Spec.parse(serde.encode("yaml", spec), template)), "; ")
			for _, want in
				{
					"comedy.premise",
					"comedy.cast[1].flaw: is required",
					"comedy.gags: needs at least 5",
					"comedy.fails",
				}
			do
				t.expect(string.find(found, want, 1, true), `{slug}: {want} -> {found}`)
			end
			local config =
				Generate.files(template, (Spec.parse(text, template)), "spec.yaml")["Config.luau"]
			t.expect(not string.find(config, "comedy", 1, true), `{slug} Config.luau ships comedy`)
		end
	end)

	t.test("broken YAML is reported, not thrown", function()
		local spec, errors = Spec.parse("zones: [", "simulator")
		t.expect(spec == nil and string.find(errors[1], "invalid YAML", 1, true))
	end)

	t.test("obby specs: sample valid, field-named errors, unknown template", function()
		local obby = fs.readFile("games/lantern-climb/spec.yaml")
		local spec, errors = Spec.parse(obby, "obby")
		t.expect(spec ~= nil and #spec.stages == 12, table.concat(errors, "\n"))
		for _, case in
			{
				{ "spinner]", "pit]", "stages[12]: must be one of" },
				{ "stage: 3,", "stage: 5,", "trails[1].stage: must be at most 4" },
				{ "stage: 9,", "stage: 6,", "trails[3].stage: must climb" },
				{ "id: moth", "id: ember", "trails[2].id: duplicate ember" },
				{ "daily: %[1,", "daily: [9,", "returns.daily[1]: must be <= 5" },
				{
					"walkSpeed: 24",
					"walkSpeed: 500",
					"monetization.passes[1].perk.walkSpeed: must be <= 50",
				},
				{
					"action: skipStage",
					"action: doubleCoins",
					"monetization.products[1].grant.action: must be skipStage",
				},
			}
		do
			local _, found = Spec.parse(string.gsub(obby, case[1], case[2], 1), "obby")
			t.expect(
				string.find(table.concat(found, "\n"), case[3], 1, true),
				`{case[2]} -> {table.concat(found, "; ")}`
			)
		end
		t.expect(select(2, Spec.parse(obby, "racer"))[1] == "template: unknown template racer")
	end)

	t.test("tycoon specs: template sample valid, broken build orders named", function()
		local yaml = serde.encode("yaml", SamplePromo.with(TycoonConfig))
		local spec, errors = Spec.parse(yaml, "tycoon")
		t.expect(spec ~= nil and #spec.buttons == 8, table.concat(errors, "\n"))
		local function broken(change: (any) -> ()): string
			local copy = serde.decode("yaml", yaml)
			change(copy)
			return table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "tycoon")), "\n")
		end
		for _, case in
			{
				{
					"buttons[1]: must be a free dropper",
					function(c)
						c.buttons[1].cost = 5
					end,
				},
				{
					"buttons[3].requires: must name an earlier",
					function(c)
						c.buttons[3].requires = "walls"
					end,
				},
				{
					"buttons[2].id: duplicate dropper1",
					function(c)
						c.buttons[2].id = "dropper1"
					end,
				},
				{
					"buttons[3]: a dropper needs value",
					function(c)
						c.buttons[3].interval = nil
					end,
				},
				{
					"cash: unknown currency Gold",
					function(c)
						c.cash = "Gold"
					end,
				},
				{
					"buttons[2].kind: must be one of",
					function(c)
						c.buttons[2].kind = "lava"
					end,
				},
			}
		do
			local found = broken(case[2])
			t.expect(string.find(found, case[1], 1, true), `{case[1]} -> {found}`)
		end
	end)

	t.test("collector specs: the template sample is valid, bad fields are named", function()
		-- Parses the collector template's sample config as a spec, with `path` set to `value`.
		local function parse(path: { any }, value: any)
			local spec = SamplePromo.with(CollectorConfig)
			spec.template, spec.slug = "collector", "goofball-heist"
			spec.theme = { primary = "#ff922b", accent = "#74c0fc" }
			local parent = spec
			for index = 1, #path - 1 do
				parent = parent[path[index]]
			end
			if #path > 0 then
				parent[path[#path]] = value
			end
			local parsed, errors = Spec.parse(serde.encode("yaml", spec), "collector")
			return parsed, table.concat(errors, "\n")
		end
		local spec, errors = parse({})
		t.expect(spec ~= nil and spec.steal.tagRange == 8, errors)
		for _, case in
			{
				{ { "cash" }, "Gold", "cash: unknown currency Gold" },
				{ { "collection", "collectibles", 1, "value" }, 5, "needs a free (value 0)" },
				{ { "collection", "collectibles", 2, "value" }, -50, "[2].value: must be >= 0" },
				{
					{ "collection", "collectibles", 2, "income" },
					2.5,
					"[2].income: expected integer",
				},
				{ { "collection", "collectibles", 3, "rarity" }, "Epic", "collection: " },
				{
					{ "monetization", "passes", 1, "perk", "slots" },
					40,
					"perk.slots: must be <= 20",
				},
				{ { "steal", "tagRange" }, 80, "steal.tagRange: must be <= 20" },
				{ { "trade", "size" }, 50, "trade.size: must be <= 8" },
			}
		do
			local _, found = parse(case[1], case[2])
			t.expect(string.find(found, case[3], 1, true), `{case[3]} -> {found}`)
		end
	end)

	t.test("grow specs: template sample valid, broken gardens named", function()
		local yaml = serde.encode("yaml", SamplePromo.with(GrowConfig))
		local spec, errors = Spec.parse(yaml, "grow")
		t.expect(spec ~= nil and #spec.seeds == 5, table.concat(errors, "\n"))
		local function broken(change: (any) -> ()): string
			local copy = serde.decode("yaml", yaml)
			change(copy)
			return table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "grow")), "\n")
		end
		for expected, change in
			{
				["coins: unknown currency Gold"] = function(c)
					c.coins = "Gold"
				end,
				["seeds[2].id: duplicate glowbean"] = function(c)
					c.seeds[2].id = "glowbean"
				end,
				["seeds[1].growSeconds: must be >= 1"] = function(c)
					c.seeds[1].growSeconds = 0
				end,
				["weather.lasts: must be shorter"] = function(c)
					c.weather.lasts = c.weather.every
				end,
				["mutations: chances times the top weather boost"] = function(c)
					c.mutations[2].chance = 0.2
				end,
				["unknown action jackpot"] = function(c)
					c.monetization.products[1].grant.action = "jackpot"
				end,
			}
		do
			local found = broken(change)
			t.expect(string.find(found, expected, 1, true), `{expected} -> {found}`)
		end
	end)

	t.test("tame specs: template sample valid, broken zones and windows named", function()
		local yaml = serde.encode("yaml", SamplePromo.with(TameConfig))
		local spec, errors = Spec.parse(yaml, "tame")
		t.expect(spec ~= nil and #spec.zones == 2, table.concat(errors, "\n"))
		for _, case in
			{
				{
					"collectibles[1].zone: unknown zone moon",
					function(c)
						c.collection.collectibles[1].zone = "moon"
					end,
				},
				{
					"zones[1]: no creature lives in pond",
					function(c)
						c.collection.collectibles[1].zone = "ridge"
						c.collection.collectibles[2].zone = "ridge"
					end,
				},
				{
					"zones[1].bond: the first zone must be open",
					function(c)
						c.zones[1].bond = 5
					end,
				},
				{
					"taming.windows.Rare: must be in (0, 1]",
					function(c)
						c.taming.windows.Rare = 2
					end,
				},
				{
					"grant.action: must be lure",
					function(c)
						c.monetization.products[1].grant.action = "gems"
					end,
				},
				{
					"roster.follow: must be <= 6",
					function(c)
						c.roster.follow = 9
					end,
				},
			}
		do
			local copy = serde.decode("yaml", yaml)
			case[2](copy)
			local found =
				table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "tame")), "\n")
			t.expect(string.find(found, case[1], 1, true), `{case[1]} -> {found}`)
		end
	end)

	t.test("raise specs: template sample valid, broken stages and care named", function()
		local yaml = serde.encode("yaml", SamplePromo.with(RaiseConfig))
		local spec, errors = Spec.parse(yaml, "raise")
		t.expect(spec ~= nil and #spec.stages == 3, table.concat(errors, "\n"))
		for expected, breakIt in
			{
				["coins: unknown currency Gems"] = function(c)
					c.coins = "Gems"
				end,
				["items[2].id: duplicate sunberry"] = function(c)
					c.items[2].id = "sunberry"
				end,
				["items[1].stat: must be one of"] = function(c)
					c.items[1].stat = "thirst"
				end,
				["stages[1].growth: the first stage must start at 0"] = function(c)
					c.stages[1].growth = 5
				end,
				["stages[3].growth: must be above the stage before"] = function(c)
					c.stages[3].growth = 100
				end,
				["evolutions.growth: must be above the last stage"] = function(c)
					c.evolutions.growth = 400
				end,
				["care: offline.floor and growth.threshold"] = function(c)
					c.care.offline.floor = 100
				end,
				["grant.action: must be stageUp"] = function(c)
					c.monetization.products[1].grant.action = "gems"
				end,
			}
		do
			local copy = serde.decode("yaml", yaml)
			breakIt(copy)
			local found =
				table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "raise")), "\n")
			t.expect(string.find(found, expected, 1, true), `{expected} -> {found}`)
		end
	end)

	t.test("any template takes translation overrides, and typos in them are named", function()
		local spec, errors = Spec.parse(
			SAMPLE .. '\ntranslations: { "Kite Rush": { es: "Carrera de cometas" } }\n',
			"simulator"
		)
		t.expect(
			spec ~= nil and spec.translations["Kite Rush"].es == "Carrera de cometas",
			table.concat(errors, "\n")
		)
		local _, typo =
			Spec.parse(SAMPLE .. '\ntranslations: { "Kite Rsh": { es: "x" } }\n', "simulator")
		t.expect(typo[1] == "translations.Kite Rsh: not a player-facing string in this spec")
		local _, bad = Spec.parse(SAMPLE .. "\ntranslations: hola\n", "simulator")
		t.expect(bad[1] == "translations: must be a map of source text to locales")
	end)

	t.test("rpg specs: template sample valid, broken references named", function()
		local yaml = serde.encode("yaml", SamplePromo.with(RpgConfig))
		local spec, errors = Spec.parse(yaml, "rpg")
		t.expect(spec ~= nil, table.concat(errors, "\n"))
		local function broken(change: (any) -> ()): string
			local copy = serde.decode("yaml", yaml)
			change(copy)
			return table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "rpg")), "\n")
		end
		for expected, change in
			{
				["classes.mystic: needs an ability"] = function(c)
					c.abilities[3].class = "warden"
				end,
				["zones.cinder_glade: unknown enemy wolf"] = function(c)
					c.zones[1].enemies[1] = "wolf"
				end,
				["quests.ember_shards: unknown collect target"] = function(c)
					c.quests[2].target = "pebble"
				end,
				["dungeons.hollow_keep: unknown boss"] = function(c)
					c.dungeons[1].boss = "dragon"
				end,
				["chest.guaranteed must be a chest item"] = function(c)
					c.dungeons[1].chest.guaranteed = "ash_blade"
				end,
				["unknown action jackpot"] = function(c)
					c.monetization.products[1].grant.action = "jackpot"
				end,
				["stats: allows at most 4 items"] = function(c)
					c.classes[1].stats = { 1, 2, 3, 4, 5 }
				end,
			}
		do
			local found = broken(change)
			t.expect(string.find(found, expected, 1, true), `want {expected}, got {found}`)
		end
	end)

	t.test("rng specs: template sample valid, broken odds and pity named", function()
		local yaml = serde.encode("yaml", SamplePromo.with(RngConfig))
		local spec, errors = Spec.parse(yaml, "rng")
		t.expect(spec ~= nil and spec.pity.after == 60, table.concat(errors, "\n"))
		local function broken(change: (any) -> ()): string
			local copy = serde.decode("yaml", yaml)
			change(copy)
			return table.concat(select(2, Spec.parse(serde.encode("yaml", copy), "rng")), "\n")
		end
		for expected, change in
			{
				["pity.rarity: must name a rarity rarer"] = function(c)
					c.pity.rarity = "Common"
				end,
				["pity.after: must be >= 2"] = function(c)
					c.pity.after = 1
				end,
				["void_halo: unknown rarity Divine"] = function(c)
					c.collection.collectibles[6].rarity = "Divine"
				end,
				["perk.luck: must be >= 1"] = function(c)
					c.monetization.passes[2].perk.luck = 0.5
				end,
				["unknown action jackpot"] = function(c)
					c.monetization.products[1].grant.action = "jackpot"
				end,
			}
		do
			local found = broken(change)
			t.expect(string.find(found, expected, 1, true), `{expected} -> {found}`)
		end
	end)
end
