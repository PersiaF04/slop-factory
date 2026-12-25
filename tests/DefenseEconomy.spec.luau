local Config = require("../templates/defense/src/shared/Config")
local Model = require("../tools/sim/models/defense")

return function(t)
	t.test("the defense economy model plays won matches and levels the loadout", function()
		local seconds = Model.matchSeconds(Config, "normal")
		-- Ten waves, each at least the slowest enemy's walk of the 140-stud path.
		t.expect(seconds > 10 * 140 / 4 and seconds < 3600, seconds)
		local state = Model.start(Config, {})
		t.expect(math.abs(Model.income(state) * seconds - 200) < 1e-6, "Coins of a won match")
		local names = {}
		for _, goal in Model.goals(state) do
			names[goal.name] = goal.cost
		end
		t.expect(names["level pebble_flinger to 2"] == 100)
		t.expect(
			names["summon frost_fern"] and names["summon frost_fern"] > 0,
			"a summon is a goal"
		)
		state.data.units.pebble_flinger = Config.levels.max
		for _, goal in Model.goals(state) do
			t.expect(goal.name ~= "level pebble_flinger to 11", "maxed units stop levelling")
		end
	end)
end
