local Config = require("../templates/defense/src/shared/Config")
local Model = require("../tools/sim/models/defense")
local Rules = require("../templates/defense/src/shared/Rules")

return function(t)
	t.test("the defense economy model plays won matches and levels the loadout", function()
		local seconds = Model.matchSeconds(Config, "normal")
		-- Ten waves, each at least the slowest enemy's walk of the 140-stud path.
		t.expect(seconds > 10 * 140 / 4 and seconds < 3600, seconds)
		local state = Model.start(Config, {})
		-- A won match pays waves, the win and killShare of every enemy's bounty.
		local bounty = 0
		for n = 1, Config.match.waves do
			for _, spawn in Rules.wave(Config, n, "normal") do
				bounty += spawn.reward
			end
		end
		local coins = 10 * Config.rewards.perWave + Config.rewards.win + math.floor(bounty * 0.75)
		t.expect(math.abs(Model.income(state) * seconds - coins) < 1e-6, "Coins of a won match")
		local names = {}
		for _, goal in Model.goals(state) do
			names[goal.name] = goal.cost
		end
		t.expect(names["level pebble_flinger to 2"] == 100)
		t.expect(names["summon frost_fern"] == nil, "no summon before the summon currency piles up")
		state.now = Config.summon.cost / state.gemsPerSecond
		local summon = nil
		for _, goal in Model.goals(state) do
			summon = if goal.name == "summon frost_fern" then goal else summon
		end
		t.expect(summon and summon.cost == 0, "a summon once wins paid for it")
		state.data.units.pebble_flinger = Config.levels.max
		local ascend = nil
		for _, goal in Model.goals(state) do
			t.expect(goal.name ~= "level pebble_flinger to 11", "maxed units stop levelling")
			ascend = if goal.name == "rebirth: ascend pebble_flinger" then goal else ascend
		end
		local before = Model.income(state)
		ascend.buy(state, 0)
		t.expect(state.data.units.pebble_flinger == 1 and Model.income(state) == before * 1.25)
	end)
end
