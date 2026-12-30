-- MinigameStats (#1756 C3): a finished run scored into the save; v7 saves carry the table.
local Config = require("../templates/simulator/src/shared/Config")
local MinigameStats = require("../templates/simulator/src/shared/MinigameStats")
local Rules = require("../templates/simulator/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local SPEC = { stars = { 100, 250, 500 } }
local MON = MinigameStats.EPOCH + 2900 * MinigameStats.WEEK -- a Monday 00:00 UTC

return function(t)
	t.test("a run records best, stars, plays and xp, and says when it is a new best", function()
		local data = {}
		local r = MinigameStats.record(
			data,
			{ id = "race", score = 260, outcome = "win", spec = SPEC },
			MON
		)
		local x = MinigameStats.XP
		t.expect(r.stars == 2 and r.newBest and r.best == 260, "first run is a best")
		t.expect(r.xp == x.play + 2 * x.star + x.win, `first-run xp {r.xp} (no best bonus)`)
		r = MinigameStats.record(
			data,
			{ id = "race", score = 90, outcome = "lose", spec = SPEC },
			MON + 60
		)
		t.expect(not r.newBest and r.best == 260 and r.stars == 0, "a worse run keeps the best")
		r = MinigameStats.record(
			data,
			{ id = "race", score = 600, outcome = "win", spec = SPEC },
			MON + 120
		)
		t.expect(
			r.newBest and r.xp == x.play + 3 * x.star + x.win + x.best,
			"beating it pays the bonus"
		)
		local e = data.minigames.race
		t.expect(e.plays == 3 and e.wins == 2 and e.stars == 3 and e.best == 600, "the entry")
		t.expect(
			MinigameStats.record(data, { id = "dive", score = -5 }, MON).score == 0,
			"no negatives"
		)
	end)

	t.test("levels climb on a square curve and cap; progress feeds the bar", function()
		t.expect(MinigameStats.level(0) == 1 and MinigameStats.level(24) == 1, "level 1")
		t.expect(MinigameStats.level(25) == 2 and MinigameStats.level(100) == 3, "25 then 100")
		t.expect(MinigameStats.level(1e9) == MinigameStats.MAX_LEVEL, "capped")
		local need, span = MinigameStats.progress(30)
		t.expect(need == 70 and span == 75, `{need}/{span}`)
	end)

	t.test("the weekly best resets on Monday, the all-time best never does", function()
		local data = {}
		MinigameStats.record(data, { id = "race", score = 400 }, MON + 5 * 86400)
		t.expect(data.minigames.race.weekBest == 400, "this week")
		MinigameStats.record(data, { id = "race", score = 50 }, MON + MinigameStats.WEEK)
		t.expect(
			data.minigames.race.weekBest == 50 and data.minigames.race.best == 400,
			"next week"
		)
	end)

	t.test("fresh saves have no minigames; v6 saves migrate on with progress kept", function()
		local schema = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Rules.defaults(Config),
			migrations = Rules.migrations,
		})
		t.expect(next(schema:fresh().minigames) == nil, "fresh")
		local data = schema:load({ _version = 6, rebirths = 2, tutorials = { race = true } }) :: any
		t.expect(
			data._version == Config.saveVersion and data.rebirths == 2 and data.tutorials.race,
			"kept"
		)
		t.expect(type(data.minigames) == "table" and next(data.minigames) == nil, "empty table")
		t.expect(data.atlas.at == 1 and next(data.atlas.stars) == nil, "v8: Sky Atlas level 1")
		local v7 = schema:load({ _version = 7, atlas = { at = 9, stars = { ["1"] = 3 } } }) :: any
		t.expect(v7.atlas.at == 9 and v7.atlas.stars["1"] == 3, "an existing atlas is kept")
		t.expect(next(data.raceLaps) == nil and data.raceDaily == -1, "v10: no laps, no daily")
		local v9 = schema:load({ _version = 9, raceLaps = { grand = 90 }, raceDaily = 3 }) :: any
		t.expect(v9.raceLaps.grand == 90 and v9.raceDaily == 3, "existing laps are kept")
	end)
end
