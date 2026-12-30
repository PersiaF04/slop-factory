local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Harness = require("./playtest/Harness")

local FRAMEWORK = {}
for _, name in
	{ "Collectibles", "Economy", "Inventory", "Multipliers", "Odds", "Playtest", "Rebirth" }
do
	FRAMEWORK[name] = require(`../packages/framework/src/{name}`)
end

-- Every template with a new-player bot in tests/playtest; the engine suite plays the same ones,
-- and tests/engine mounts each one's shared folder.
local BOTS = {}
for _, file in fs.readDir("tests/playtest") do
	local name = string.match(file, "^(%l%w*)%.luau$")
	if name then
		table.insert(BOTS, name)
	end
end

-- One template table per bot: the playtest cache keys on it, so every check in the suite
-- shares a template's single run instead of replaying it per check.
local TEMPLATES = {}
local function template(name: string)
	if not TEMPLATES[name] then
		TEMPLATES[name] = {
			Config = require(`../templates/{name}/src/shared/Config`),
			Rules = require(`../templates/{name}/src/shared/Rules`),
			Meta = fs.isFile(`templates/{name}/src/shared/Meta.luau`)
				and require(`../templates/{name}/src/shared/Meta`),
			Sim = fs.isFile(`templates/{name}/src/shared/Sim.luau`)
				and require(`../templates/{name}/src/shared/Sim`),
			Bot = require(`./playtest/{name}`),
		}
	end
	return TEMPLATES[name]
end

return function(t)
	local cache = Harness.cache()
	for _, name in BOTS do
		t.test(`{name}: a new player meets the bar, or it is pending its lift`, function()
			local ok, report = Harness.play(name, FRAMEWORK, template(name), cache)
			print(report)
			t.expect(ok, report)
		end)
	end

	t.test("every bot game buys or upgrades within 30 s", function()
		for _, name in BOTS do
			local metrics = Harness.metrics(FRAMEWORK, template(name), cache)
			local at = metrics.firstPurchase
			t.expect(at and at <= FRAMEWORK.Playtest.BAR.firstPurchase, `{name}: first buy {at}`)
		end
	end)

	t.test(
		"simulator and Kite Rush meet onboarding bars: reward <=10s, hatch <=60s, zone <=5m, return skips tour",
		function()
			local Onboarding = require("../packages/framework/src/Onboarding")
			local Tour = require("../templates/simulator/src/shared/Tour")
			local sim = template("simulator")
			local cases = {
				simulator = sim,
				["kite-rush"] = {
					Config = require("../games/kite-rush/Config"),
					Rules = sim.Rules,
					Bot = sim.Bot,
				},
			}
			for label, entry in cases do
				local metrics = Harness.metrics(FRAMEWORK, entry, cache)
				local flow = Onboarding.new(
					{ steps = Tour.steps(entry.Config), nextGoal = Tour.nextGoal(entry.Config) },
					{
						analytics = { custom = function() end, onboarding = function() end },
						grant = function() end,
					}
				)
				flow.start("returning", true)
				local view = flow.view("returning")
				local skipped = view.done and view.hint == nil and view.step == nil
				local failures = FRAMEWORK.Playtest.checkOnboarding(metrics, skipped)
				t.expect(#failures == 0, `{label}: {table.concat(failures, "; ")}`)
			end
		end
	)

	t.test("every bot game's report carries its R01 first-reward line", function()
		for _, name in BOTS do
			local metrics = Harness.metrics(FRAMEWORK, template(name), cache)
			local _, report = Harness.play(name, FRAMEWORK, template(name), cache)
			local r01 = string.match(report, "\n  (R01 first reward [^\n]+)$")
			t.expect(r01 == FRAMEWORK.Playtest.r01(metrics), `{name}: {report}`)
		end
		local pending = Harness.PENDING
		Harness.PENDING = { simulator = "a test lift" }
		local _, report = Harness.play("simulator", FRAMEWORK, template("simulator"), cache)
		Harness.PENDING = pending
		t.expect(string.find(report, "from PENDING\n  R01 first reward at 1 s", 1, true), report)
	end)

	t.test("the fighter bot's onboarding grant comes when the server's does", function()
		local server = fs.readFile("templates/fighter/src/server/init.server.luau")
		local seconds = tonumber(string.match(server, "rewardSeconds = (%d+)"))
		t.expect(seconds == require("./playtest/fighter").GRANT_AT, "rewardSeconds")
		t.expect(string.find(server, "local amount = Config.gear[1].cost", 1, true))
	end)

	t.test("the engine test place mounts every bot's template", function()
		local project = serde.decode("json", fs.readFile("tests/engine/default.project.json"))
		local mounted = project.tree.ReplicatedStorage.Templates
		for _, name in BOTS do
			t.expect(
				mounted[name] ~= nil,
				`tests/engine/default.project.json lacks Templates.{name}`
			)
		end
	end)

	t.test(
		"the simulator bot trains, upgrades, fumbles, hatches and equips through the real rules",
		function()
			local sim = template("simulator")
			local f = FRAMEWORK
			local collection = f.Collectibles.new(sim.Config.collection)
			local player = sim.Bot.new(sim.Config, {
				rules = sim.Rules,
				economy = f.Economy.new(sim.Config.currencies),
				inventory = f.Inventory.new({ collection = collection, capacity = 5, slots = 1 }),
				roll = function()
					return collection.byRarity.Rare[1]
				end,
				total = f.Multipliers.total,
			})
			local events = player:step(0.2)
			t.expect(events[1] == "reward" and player.data.currencies.Breeze == 1, "one tap")
			t.expect(events[2] == "funny", "an egg tapped too early fumbles")
			t.expect(math.abs(player:goals().next - 24 / 5) < 1e-9, "first upgrade in 4.8 s at 5/s")
			t.expect(player:step(1)[2] == nil, "at most one fumble every few seconds")
			player.data.currencies.Breeze = 524
			events = player:step(0.4)
			local uid = next(player.data.inventory)
			t.expect(player.data.upgrade == 1, "bought the upgrade first")
			t.expect(uid and player.data.inventory[uid].equipped, "then hatched and equipped")
			t.expect(events[2] == "wow", "a rare hatch is a wow")
			t.expect(player:goals().long == "Windy Cliffs")
		end
	)

	t.test("the obby bot climbs at a first-timer's pace and laps through the real rules", function()
		local obby = template("obby")
		local player = obby.Bot.new(obby.Config, obby.Bot.deps(FRAMEWORK, obby))
		local events = {}
		for now = 1, 8 do
			events = player:step(now)
		end
		t.expect(events[1] == "reward" and player.data.stage == 2, "stage 1 in 8 s")
		t.expect(
			player:goals().next == 8 and player:goals().long == "Unlock Ember Trail at checkpoint 3"
		)
		for now = 9, 16 do
			events = player:step(now)
		end
		t.expect(events[2] == "wow" and player.data.trail == "ember", "first trail at 16 s")
		for now = 17, 600 do
			player:step(now)
		end
		t.expect(player.data.bestTime > 0 and player.data.deaths > 0, "laps timed, falls counted")
	end)

	t.test("the tycoon bot builds, collects and upgrades through the real rules", function()
		local tycoon = template("tycoon")
		local player = tycoon.Bot.new(tycoon.Config, tycoon.Bot.deps(FRAMEWORK, tycoon))
		t.expect(player:step(1)[1] == "reward" and player.data.built.dropper1, "free starter")
		local events = {}
		for now = 2, 10 do
			events = player:step(now)
		end
		t.expect(events[1] == "reward" and player.data.currencies.Cash == 9, "9 s of drops at 10 s")
		t.expect(player:goals().next == 6 and string.find(player:goals().long, "^Rebirth 1"))
		local wow = nil
		for now = 11, 180 do
			if table.find(player:step(now), "wow") and not wow then
				wow = now
			end
		end
		t.expect(wow == 120 and player.data.built.dropper2, `Moss Press triples income at {wow} s`)
	end)

	t.test("the grow bot buys, plants, harvests and sells through the real rules", function()
		local grow = template("grow")
		local player = grow.Bot.new(grow.Config, grow.Bot.deps(FRAMEWORK, grow))
		-- Onboarding's 60 coins: the dearest seed first (a Sunpea), then Glowbeans.
		local first = player:step(1)
		t.expect(first[1] == "purchase" and player.data.beds["1"].seed == "sunpea", "first seed")
		t.expect(player.data.beds["3"].seed == "glowbean" and player.data.beds["4"] == nil)
		t.expect(player:goals().next == 25 and player:goals().long == "expand 250")
		local events = {}
		for now = 2, 26 do
			events = player:step(now)
		end
		t.expect(events[1] == "reward" and player.data.beds["1"] ~= nil, "sold, then replanted")
		local fails = FRAMEWORK.Playtest.run(
			grow.Bot.new(grow.Config, grow.Bot.deps(FRAMEWORK, grow)),
			120,
			1
		).fails
		t.expect(fails >= 2 and fails <= 120 / grow.Bot.FUMBLE_EVERY, `funny fails: {fails}`)
	end)

	t.test("the collector bot buys off the belt and places through the real rules", function()
		local collector = template("collector")
		local player = collector.Bot.new(collector.Config, collector.Bot.deps(FRAMEWORK, collector))
		local first, goals = {}, {}
		for now = 1, 600 do
			for _, event in player:step(now) do
				first[event] = first[event] or now
			end
			goals = player:goals()
			t.expect(goals.next and goals.next <= 120, `a next goal at {now} s`)
		end
		t.expect(
			first.reward == 3 and first.wow == 102,
			`buy at {first.reward}, Rare at {first.wow}`
		)
		t.expect(first.funny and first.funny < first.wow, "taps a Rare it can't afford first")
		local placed = 0
		for _, item in player.data.inventory do
			placed += if item.equipped then 1 else 0
			t.expect(not item.equipped or item.id == "moon_muffin", `{item.id} still placed`)
		end
		t.expect(placed == 4 and goals.long == "Rebirth 30000", "a full base of Legendaries")
	end)
end
