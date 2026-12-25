local Catalogue = require("../packages/framework/src/Catalogue")
local Economy = require("../packages/framework/src/Economy")
local LiveEvents = require("../packages/framework/src/LiveEvents")
local LiveOps = require("../packages/framework/src/LiveOps")
local Config = require("../templates/obby/src/shared/Config")
local Engine = require("../tools/sim/engine")
local Model = require("../tools/sim/models/obby")
local Rules = require("../templates/obby/src/shared/Rules")

return function(t)
	t.test("sample config lays out every stage and passes the catalogue", function()
		local stages = Rules.layout(Config)
		t.expect(#stages == #Config.stages and #stages[1] == 2 and #stages[2] == 1)
		t.expect(stages[3][1].offset[3] == 2 * Rules.STAGE_LENGTH + 20, "beam placed in stage 3")
		Catalogue.new(Config.monetization, {})
		t.expect(not pcall(Rules.layout, { stages = { "steps", "pit" } }), "unknown module")
	end)

	t.test("checkpoints only count in order", function()
		local data = {}
		t.expect(not Rules.reach(data, 3, 8), "can't jump ahead")
		t.expect(Rules.reach(data, 2, 8) and data.stage == 2 and data.best == 2)
		t.expect(
			not Rules.reach(data, 2, 8) and not Rules.reach(data, 1, 8),
			"going back changes nothing"
		)
		t.expect(Rules.reach(data, 3, 8) and data.stage == 3)
	end)

	t.test("skip advances one stage and refuses at the finish", function()
		local data = { stage = 8 }
		t.expect(Rules.skip(data, 8) and data.stage == 9 and data.best == 9, "skip onto the finish")
		t.expect(not Rules.skip(data, 8) and data.stage == 9, "nothing left to skip")
	end)

	t.test("one checkpoint per stage start plus the finish, climbing", function()
		local pads = Rules.checkpoints(Config)
		t.expect(#pads == #Config.stages + 1 and pads[1].number == 1)
		for i = 2, #pads do
			t.expect(
				pads[i].position[2] > pads[i - 1].position[2]
					and pads[i].position[3] > pads[i - 1].position[3]
			)
		end
	end)

	t.test("stage label", function()
		t.expect(Rules.stageLabel(1, 8) == "Stage 1 / 8" and Rules.stageLabel(9, 8) == "Finished!")
	end)

	t.test("hazard modules carry kill parts; spinners spin", function()
		local stages = Rules.layout({ stages = { "lava", "spinner" } })
		t.expect(stages[1][3].kill and not stages[1][3].spin and not stages[1][1].kill)
		t.expect(stages[2][2].kill and stages[2][2].spin)
		t.expect(stages[1][3].offset[2] < 0, "lava sits under the platforms")
		local data = Rules.defaults()
		Rules.died(data)
		t.expect(data.deaths == 1 and data.stage == 1, "a death keeps the checkpoint")
	end)

	t.test("difficulty bands ramp from easy to extreme", function()
		t.expect(Rules.band(1, 12) == 1 and Rules.band(6, 12) == 2 and Rules.band(12, 12) == 4)
	end)

	t.test("trails unlock from the best checkpoint and gate equipping", function()
		t.expect(Rules.trailAt(Config, 3).id == "ember" and Rules.trailAt(Config, 4) == nil)
		local data = Rules.defaults()
		t.expect(not Rules.equip(Config, data, "ember") and data.trail == "", "locked")
		data.best = 3
		t.expect(Rules.equip(Config, data, "ember") and data.trail == "ember")
		t.expect(not Rules.equip(Config, data, "moth") and not Rules.equip(Config, data, "nope"))
	end)

	t.test("goals: always a next checkpoint and a longer climb", function()
		local data = Rules.defaults()
		local goals = Rules.goals(Config, data)
		t.expect(goals.next == "Reach checkpoint 2", goals.next)
		t.expect(goals.long == "Unlock Ember Trail at checkpoint 3", goals.long)
		data.stage, data.best = 12, 12
		goals = Rules.goals(Config, data)
		t.expect(
			goals.next == "Reach the finish"
				and goals.long == "Unlock Top Lantern Trail at checkpoint 13"
		)
		data.stage, data.best = 13, 13
		goals = Rules.goals(Config, data)
		t.expect(goals.next == "Finished! Show off a trail")
		t.expect(goals.long == "Next lap: climb it without skips for a time", "never an empty rail")
	end)

	t.test("first trail lands within a few stages of the start", function()
		t.expect(
			Config.trails[1].stage <= 4
				and Config.trails[#Config.trails].stage == #Config.stages + 1
		)
	end)

	t.test("daily streak pays free skip tokens, spent one stage at a time", function()
		local economy, data, DAY = Economy.new({ "skips" }), Rules.defaults(), 86400
		local clock = 20000 * DAY
		local live = LiveOps.new({
			config = Rules.liveops({ events = {} }, Config.returns), -- a generated game's block
			saves = {
				get = function()
					return data
				end,
			},
			economy = economy,
			multipliers = {},
			store = {
				GetAsync = function()
					return nil
				end,
			},
			clock = function()
				return clock
			end,
		})
		t.expect(not Rules.useToken(economy, "p", data, 12), "no token yet")
		for day = 0, 6 do
			clock = 20000 * DAY + day * DAY
			t.expect(live.claim("p"), `day {day + 1} claims`)
		end
		t.expect(data.currencies.skips == 8 and data.daily.streak == 7, "day 7 pays double")
		clock += 60
		t.expect(not live.claim("p") and data.currencies.skips == 8, "once a day")
		t.expect(Rules.useToken(economy, "p", data, 12) and data.stage == 2)
		t.expect(data.currencies.skips == 7, "one token per skip")
		data.stage = 13
		t.expect(
			not Rules.useToken(economy, "p", data, 12) and data.currencies.skips == 7,
			"kept at the finish"
		)
	end)

	t.test("laps: only clean, faster laps set the record; goals then chase it", function()
		t.expect(
			Rules.clock(65.34) == "1:05.3" and Rules.clock(9.96) == "0:10.0",
			Rules.clock(65.34)
		)
		local data = Rules.defaults()
		t.expect(
			not Rules.finish(data, 50, false) and data.bestTime == 0,
			"a skipped lap never counts"
		)
		t.expect(Rules.finish(data, 312.44, true) and data.bestTime == 312.4)
		t.expect(
			not Rules.finish(data, 400, true) and data.bestTime == 312.4,
			"slower keeps the best"
		)
		t.expect(Rules.finish(data, 290, true) and data.bestTime == 290)
		data.stage, data.best = 13, 13
		Rules.lap(data)
		t.expect(data.stage == 1 and data.best == 13, "a new lap keeps best and trails")
		local goals = Rules.goals(Config, data)
		t.expect(goals.long == "Beat your best lap: 4:50.0", goals.long)
	end)

	t.test("weekend event: a lap on Saturday or Sunday earns its trail once", function()
		local saturday, monday = 20001 * 86400, 20003 * 86400 -- unix days 2 and 4 mod 7
		t.expect(
			Rules.weekend(LiveEvents, saturday + 3600) and not Rules.weekend(LiveEvents, monday)
		)
		local data = Rules.defaults()
		t.expect(not Rules.equip(Config, data, "moonlit"), "not earned yet")
		t.expect(
			Rules.goals(Config, data, true).long
				== "Weekend: finish a lap for Moonlit Weekend Trail"
		)
		t.expect(not Rules.earnWeekend(data, false) and Rules.earnWeekend(data, true))
		t.expect(not Rules.earnWeekend(data, true), "only once")
		t.expect(
			Rules.equip(Config, data, "moonlit")
				and Rules.trail(Config, "moonlit").color == "#9775fa"
		)
		t.expect(Rules.goals(Config, data, true).long ~= nil and Rules.trail(Config, "nope") == nil)
	end)

	t.test("offline: a night away pays one free skip, a first visit nothing", function()
		local data, now = Rules.defaults(), 1798200000
		t.expect(Rules.offline(Config, data, now) == 0, "first visit")
		data.lastSeen = now - 7 * 3600
		t.expect(Rules.offline(Config, data, now) == 0, "under 8 hours")
		data.lastSeen = now - 30 * 3600
		t.expect(Rules.offline(Config, data, now) == 1, "one skip however long away")
	end)

	t.test("friend goal: the friend just ahead, then top of your friends", function()
		local names = { [2] = "Ada", [3] = "Bo" }
		local entries = {
			{ userId = 1, score = 3, rank = 3 }, -- stale: your live best wins
			{ userId = 2, score = 12, rank = 1 },
			{ userId = 3, score = 7, rank = 2 },
		}
		t.expect(Rules.friendGoal(entries, 1, 5, names) == "Pass Bo: stage 7")
		t.expect(Rules.friendGoal(entries, 1, 9, names) == "Pass Ada: stage 12")
		t.expect(Rules.friendGoal(entries, 1, 13, names) == "Top of your friends")
		t.expect(Rules.friendGoal({ entries[1] }, 1, 5, names) == "", "no friends playing")
	end)

	t.test(
		"pace: harder bands and hazards take longer; one model for the bot and the sim",
		function()
			t.expect(Rules.pace(Config, 1) == 8 and Rules.pace(Config, 4) == 19, "lava in band 2")
			t.expect(
				Rules.pace(Config, 12) == 29
					and Rules.hazard(Config, 12)
					and not Rules.hazard(Config, 1)
			)
		end
	)

	t.test(
		"sim: trails, then laps, priced in climbing seconds; a far-off trail is a dead zone",
		function()
			local state = Model.start(Config, {})
			local costs = {}
			for _ = 1, 5 do
				local goal = Model.goals(state)[1]
				table.insert(costs, goal.cost)
				goal.buy(state)
			end
			t.expect(table.concat(costs, ",") == "16,40,55,99,5", table.concat(costs, ","))
			t.expect(Model.goals(state)[1].cost == 215 and Model.goals(state)[1].name == "lap 2")
			local rules =
				{ player = { sessionsPerDay = 1, sessionMinutes = 30 }, deadZoneSeconds = 300 }
			rules.maxDailyIncomeGrowth, rules.rebirthPaybackSeconds = 20, 1800
			local stages = table.create(30, "spinner")
			local far = { stages = stages, trails = { { id = "x", name = "X", stage = 31 } } }
			local breaks = Engine.breaks(Engine.run(Model, far, rules, 1), rules)
			t.expect(#breaks > 0 and string.find(breaks[1], "for trail x", 1, true), breaks[1])
		end
	)
end
