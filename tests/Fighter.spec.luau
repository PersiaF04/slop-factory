local fs = require("@lune/fs")
local Config = require("../templates/fighter/src/shared/Config")
local Analytics = require("../packages/framework/src/Analytics")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/fighter/src/shared/Rules")

return function(t)
	t.test("training adds gain times the server multiplier, paced by the cooldown", function()
		local data = {}
		t.expect(Rules.train(Config, data, "power", 100, 1))
		local ok, reason = Rules.train(Config, data, "power", 100.1, 1)
		t.expect(not ok and reason == "too fast" and data.stats.power == 1)
		t.expect(Rules.train(Config, data, "power", 100.5, 2) and data.stats.power == 3)
		t.expect(
			Rules.train(Config, data, "speed", 101, 0.5) and data.stats.speed == 1,
			"never below x1"
		)
	end)

	t.test("unknown stats are refused and a backwards clock does not lock training", function()
		local data = {}
		t.expect(not Rules.train(Config, data, "luck", 0, 1) and data.stats == nil)
		Rules.train(Config, data, "spirit", 500, 1)
		t.expect(Rules.train(Config, data, "spirit", 10, 1) and data.stats.spirit == 2)
	end)

	t.test("property: a burst of intents trains at most once per cooldown", function()
		local data = {}
		for i = 0, 999 do
			Rules.train(Config, data, "power", i * 0.01, 1) -- 10 seconds of spam
		end
		t.expect(data.stats.power <= 10 / Config.train.cooldown + 1, tostring(data.stats.power))
	end)

	t.test("ranks run E to S by total stats", function()
		t.expect(Rules.rank(Config, 0).id == "E" and Rules.rank(Config, 99).id == "E")
		t.expect(Rules.rank(Config, 100).id == "D" and Rules.rank(Config, 29999).id == "A")
		t.expect(
			Rules.rank(Config, 10 ^ 9).id == "S" and Rules.rank(Config, 10 ^ 9).name == "Sunburst"
		)
		t.expect(Rules.total(Config, { stats = { power = 60, speed = 30, spirit = 10 } }) == 100)
	end)

	t.test("techniques unlock by their own stat", function()
		local data = { stats = { power = 30, speed = 10, spirit = 60 } }
		local ids = {}
		for _, technique in Rules.techniques(Config, data) do
			table.insert(ids, technique.id)
		end
		t.expect(table.concat(ids, ",") == "crash_spoon,lantern_heart", table.concat(ids, ","))
		t.expect(#Rules.techniques(Config, {}) == 0)
	end)

	t.test("a fresh save trains from zero and the view shows rank and techniques", function()
		local data = Rules.defaults(Config)
		t.expect(data.currencies.Coins == 0 and data.stats.power == 0)
		t.expect(Rules.train(Config, data, "power", 1766619000, 1), "a zero timer never blocks")
		data.stats.power, data.stats.spirit = 30, 70
		local view = Rules.view(Config, data)
		t.expect(view.total == 100 and view.rank == "D" and view.rankName == "Puddle")
		t.expect(
			table.concat(view.techniques, ",") == "crash_spoon,lantern_heart"
				and view.transformedAt == 0
		)
	end)
	t.test("the HUD's next goal is the nearest milestone and the long goal is further", function()
		local fresh = Rules.goals(Config, Rules.defaults(Config))
		t.expect(fresh.next.name == "Toast Tongs" and fresh.next.need == 20, fresh.next.name)
		t.expect(fresh.long.name == "Toast Glow" and fresh.long.need == 2000, fresh.long.name)
		local glowing =
			{ stats = { power = 2000 }, transform = { unlocked = { toast_glow = true } } }
		t.expect(Rules.goals(Config, glowing).long.name == "Comet", "next tier waits on a raid")
		local mid = Rules.goals(Config, { stats = { power = 30, speed = 30, spirit = 50 } })
		t.expect(
			mid.next.name == "Lantern Heart" and mid.next.have == 50 and mid.next.stat == "spirit"
		)
		local late =
			{ gear = 7, ascensions = 1, stats = { power = 2500, speed = 150, spirit = 220 } }
		local goals = Rules.goals(Config, late)
		t.expect(goals.next.name == "Comet" and goals.next.need == 8000)
		t.expect(goals.long.name == "Fresh Batch" and goals.long.need == 3200, goals.long.name)
		late.ascensions = 0 -- 2870 stats: the ascension is in reach, so it is the next goal
		t.expect(Rules.goals(Config, late).next.name == "Fresh Batch")
		local single = table.clone(Config)
		single.transformation = { name = "One Form", total = 1500 }
		t.expect(Rules.goals(single, Rules.defaults(Config)).long.name == "One Form")
	end)

	t.test("property: a next goal is always on screen, ascending whenever it is ready", function()
		local data = Rules.defaults(Config)
		data.gear = #Config.gear
		for step = 1, 12000 do
			local stat = Config.stats[step % #Config.stats + 1]
			data.stats[stat] += 3
			local goals = Rules.goals(Config, data)
			t.expect(goals.next and goals.long ~= goals.next, tostring(step))
			if goals.next.name == Config.ascension.name then
				t.expect(Rules.ascend(Config, data), "ready means it works")
			else
				t.expect(goals.next.need > goals.next.have, goals.next.name)
			end
		end
		t.expect(Rules.view(Config, data).ascensions >= 3, "several ascensions on the way")
	end)
	t.test("gear is bought in order with coins, once each, and multiplies training", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		t.expect(Rules.gearMultiplier(Config, data) == 1)
		local ok, reason = Rules.buyGear(Config, economy, nil, data, "toast_tongs")
		t.expect(not ok and reason == "not enough Coins" and not data.gear, reason)
		data.currencies.Coins = 120
		t.expect(Rules.goals(Config, data).next.name == "Toast Tongs")
		t.expect(
			not Rules.buyGear(Config, economy, nil, data, "wooden_spatula"),
			"skips the ladder"
		)
		t.expect(Rules.buyGear(Config, economy, nil, data, "toast_tongs"))
		t.expect(not Rules.buyGear(Config, economy, nil, data, "toast_tongs"), "only once")
		t.expect(data.gear == 1 and data.currencies.Coins == 100)
		t.expect(math.abs(Rules.gearMultiplier(Config, data) - 1.1) < 1e-9)
		t.expect(Rules.buyGear(Config, economy, nil, data, "wooden_spatula"))
		t.expect(math.abs(Rules.gearMultiplier(Config, data) - 1.6) < 1e-9)
		t.expect(Rules.view(Config, data).gear == 2 and data.currencies.Coins == 50)
		data.gear = 99 -- a save from a spec with more gear never over-counts
		t.expect(math.abs(Rules.gearMultiplier(Config, data) - 9.1) < 1e-9)
		t.expect(not Rules.buyGear(Config, economy, nil, data, "sunrise_griddle"))
	end)

	t.test("property: gear costs climb by at most x3 and the first raid buys the first", function()
		for i = 2, #Config.gear do
			local step = Config.gear[i].cost / Config.gear[i - 1].cost
			t.expect(step > 1 and step <= 3, Config.gear[i].id)
		end
		t.expect(
			Config.gear[1].cost <= Config.raids[1].reward,
			"the first raid buys the first gear"
		)
	end)
	t.test("the server logs only documented events and trains with the gear multiplier", function()
		local server = fs.readFile("templates/fighter/src/server/init.server.luau")
		for name in string.gmatch(server, "analytics%.custom%(%w+, ([^,%)]+)") do
			local quoted = string.match(name, '^"(%w+)"$')
			t.expect(quoted and table.find(Analytics.CUSTOM, quoted), `undocumented event {name}`)
		end
		t.expect(string.find(server, 'guarded("BuyGear", { Validate.oneOf(gearIds) }', 1, true))
		t.expect(string.find(server, "* Rules.gearMultiplier(Config, data)", 1, true))
	end)
	t.test("time away pays coins per hour up to the cap, once, and never backwards", function()
		local data, offline = Rules.defaults(Config), Config.returns.offline
		t.expect(Rules.offline(Config, data, 1000) == 0 and data.seenAt == 1000, "first visit")
		t.expect(Rules.offline(Config, data, 1000 + 2 * 3600) == 2 * offline.perHour)
		t.expect(Rules.offline(Config, data, 1000 + 2 * 3600) == 0, "paid once")
		local week = 1000 + 2 * 3600 + 7 * 86400
		t.expect(Rules.offline(Config, data, week) == offline.maxHours * offline.perHour, "capped")
		t.expect(Rules.offline(Config, data, 0) == 0 and data.seenAt == 0, "clock went back")
	end)

	t.test("the daily streak pays its coins once a day and day 7 pays the most", function()
		local economy, data = Economy.new(Config.currencies), Rules.defaults(Config)
		local daily, day = Rules.daily(Config), 1766620800
		t.expect(DailyStreak.claim(daily, economy, nil, data, day))
		t.expect(not DailyStreak.claim(daily, economy, nil, data, day + 3600), "once a day")
		t.expect(data.currencies.Coins == Config.returns.daily[1])
		t.expect(Rules.view(Config, data).streak == 1)
		local best = 0
		for _, coins in Config.returns.daily do
			best = math.max(best, coins)
		end
		t.expect(Config.returns.daily[7] == best, "a D7 reason to return")
	end)

	t.test("the server pays the offline hook on join and pushes the streak to the panel", function()
		local server = fs.readFile("templates/fighter/src/server/init.server.luau")
		t.expect(string.find(server, "Rules.offline(Config, data, os.time())", 1, true))
		t.expect(string.find(server, "live.push(player)", 1, true))
		t.expect(string.find(server, "data.seenAt = os.time()", 1, true))
	end)
	t.test("game-feel moments: training pops its gain, rank ups and unlocks are a wow", function()
		local before = Rules.view(Config, { stats = { power = 24, speed = 0, spirit = 0 } })
		t.expect(next(Rules.moments(nil, before)) == nil, "the first sync plays nothing")
		local after =
			Rules.view(Config, { gear = 1, stats = { power = 26, speed = 0, spirit = 0 } })
		local moments = Rules.moments(before, after)
		t.expect(moments.trained == 2 and moments.gear and moments.unlocked, "Crash Spoon at 25")
		t.expect(not moments.rankUp and not Rules.moments(after, after).trained)
		local ranked =
			Rules.view(Config, { gear = 1, stats = { power = 100, speed = 0, spirit = 0 } })
		t.expect(Rules.moments(after, ranked).rankUp)
	end)
	t.test("the power board shows the top three and the viewer's gap to the next above", function()
		local entries = {
			{ userId = 1, name = "Ada", score = 900, rank = 1 },
			{ userId = 2, name = "Bo", score = 500, rank = 2 },
			{ userId = 3, name = "Cy", score = 300, rank = 3 },
			{ userId = 4, name = "Di", score = 120, rank = 4 },
		}
		local rows = Rules.boardRows(entries, { userId = 9, name = "Me", score = 100 }, 3)
		t.expect(#rows == 4 and rows[1] == "#1 Ada 900" and rows[3] == "#3 Cy 300", rows[3])
		t.expect(rows[4] == "▶ Me 100  +21 → #4", rows[4])
		local top = Rules.boardRows(entries, { userId = 1, name = "Ada", score = 950 }, 3)
		t.expect(top[4] == "▶ Ada 950", "the leader has no one to pass")
		local few = Rules.boardRows({ entries[1] }, { userId = 1, name = "Ada", score = 900 }, 3)
		t.expect(#few == 1, "listed on a short board: no extra row")
		t.expect(#Rules.boardRows({}, { userId = 5, name = "New", score = 0 }, 3) == 1)
	end)

	t.test("the server writes power scores and sends every player the board", function()
		local server = fs.readFile("templates/fighter/src/server/init.server.luau")
		t.expect(
			string.find(server, "board.submit(player.UserId, Rules.total(Config, data))", 1, true)
		)
		t.expect(string.find(server, "boardSync:FireClient(player, Rules.boardRows(", 1, true))
	end)
	t.test(
		"the timed event runs `lasts` minutes every `every` hours and boosts training",
		function()
			local event, day = Config.returns.event, 1766620800 -- a UTC midnight
			local boost, left = Rules.event(Config, day + 60)
			t.expect(boost == event.boost and left == event.lasts * 60 - 60, tostring(left))
			boost, left = Rules.event(Config, day + event.lasts * 60)
			t.expect(
				boost == 0 and left == (event.every * 60 - event.lasts) * 60,
				"off until the next"
			)
			t.expect(Rules.event(Config, day + event.every * 3600) == event.boost, "and on again")
			local server = fs.readFile("templates/fighter/src/server/init.server.luau")
			t.expect(string.find(server, "* (1 + Rules.event(Config, os.time()))", 1, true))
		end
	)
	t.test(
		"ascending resets stats only, for a lasting training bonus, at a growing need",
		function()
			local data = Rules.defaults(Config)
			data.gear, data.currencies.Coins, data.stats.power = 2, 99, 1999
			t.expect(not Rules.ascend(Config, data) and Rules.ascendMultiplier(Config, data) == 1)
			data.stats.power = 2000
			t.expect(Rules.ascend(Config, data) and data.stats.power == 0 and data.ascensions == 1)
			t.expect(data.gear == 2 and data.currencies.Coins == 99, "coins and gear stay")
			t.expect(
				Rules.ascendMultiplier(Config, data) == 1.5
					and Rules.ascendNeed(Config, data) == 3200
			)
			local before = Rules.view(Config, { ascensions = 0, stats = { power = 2000 } })
			t.expect(Rules.moments(before, Rules.view(Config, data)).ascended, "a wow on the HUD")
			local server = fs.readFile("templates/fighter/src/server/init.server.luau")
			t.expect(string.find(server, 'guarded("Ascend", {}, 1,', 1, true))
			t.expect(string.find(server, "* Rules.ascendMultiplier(Config, data)", 1, true))
		end
	)
end
