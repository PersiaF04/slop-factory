local Config = require("../templates/raise/src/shared/Config")
local Rules = require("../templates/raise/src/shared/Rules")

local function full()
	return { hunger = 100, mood = 100, energy = 100 }
end

return function(t)
	t.test("stats decay per minute online, down to zero", function()
		local stats = full()
		Rules.decay(Config, stats, 600, false)
		t.expect(stats.hunger == 80 and stats.mood == 85 and stats.energy == 90)
		Rules.decay(Config, stats, 24 * 3600, false)
		t.expect(stats.hunger == 0 and stats.mood == 0 and stats.energy == 0)
		local fresh = {}
		Rules.decay(Config, fresh, -60, false)
		t.expect(fresh.hunger == 100, "missing stats start full; a backwards clock decays nothing")
	end)

	t.test("offline decay is capped in time and floored", function()
		local stats = full()
		Rules.decay(Config, stats, 3600, true)
		t.expect(stats.hunger == 20 and stats.mood == 20 and stats.energy == 40)
		local week = { hunger = 100, mood = 100, energy = 100 }
		Rules.decay(Config, week, 7 * 24 * 3600, true)
		t.expect(week.energy == 20, "a week offline costs no more than the cap")
		local low = { hunger = 5, mood = 50, energy = 100 }
		Rules.decay(Config, low, 600, true)
		t.expect(low.hunger == 5 and low.mood == 35, "a stat below the floor stays put")
		local capped = { hunger = 100, mood = 100, energy = 100 }
		Rules.decay(Config, capped, 9 * 3600, true)
		t.expect(capped.energy == 20 and Config.care.offline.seconds == 8 * 3600)
	end)

	t.test("stages follow growth thresholds", function()
		t.expect(Rules.stage(Config, 0).id == "baby" and Rules.stage(Config, 99).id == "baby")
		t.expect(Rules.stage(Config, 100).id == "teen" and Rules.stage(Config, 399).id == "teen")
		t.expect(Rules.stage(Config, 400).id == "adult" and Rules.stage(Config, 5000).id == "adult")
	end)

	t.test("evolution branches on the most-cared stat, once", function()
		local data = { growth = 999, cared = { hunger = 3, mood = 9, energy = 9 } }
		t.expect(Rules.evolve(Config, data) == nil and Rules.form(Config, data).id == "adult")
		data.growth = 1000
		t.expect(Rules.evolve(Config, data).id == "jolly_puff", "a mood/energy tie goes to mood")
		data.cared.energy = 50
		t.expect(Rules.evolve(Config, data) == nil and Rules.form(Config, data).id == "jolly_puff")
		t.expect(Rules.branch(Config, {}).id == "glutton_puff", "no care at all: first branch")
		t.expect(Rules.branch(Config, { energy = 1 }).id == "storm_puff")
	end)
end
