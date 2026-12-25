-- The rpg economy model (tools/sim/models/rpg.luau); max level is where its goals run out.
local fs = require("@lune/fs")
local Config = require("../templates/rpg/src/shared/Config")
local Engine = require("../tools/sim/engine")
local Model = require("../tools/sim/models/rpg")
local Sim = require("../tools/sim/sim")

return function(t)
	t.test("the sample rpg has no dead zone before max level, then runs out of goals", function()
		local report = Engine.run(Model, Config, Sim.RULES, 7)
		local breaks = Engine.breaks(report, Sim.RULES)
		t.expect(
			#breaks == 1 and string.find(breaks[1], "forever for nothing left"),
			table.concat(breaks, "; ")
		)
		local maxed = report.deadZones[1].at
		t.expect(maxed > 3600 and maxed < 3 * 3600, `max level at {maxed} s`)
	end)

	t.test("the golden rpg without a bounty waits over 5 minutes for a level", function()
		local _, breaks = Sim.spec(fs.readFile("games/brinehollow-quest/spec.yaml"), 7)
		t.expect(string.find(table.concat(breaks, "\n"), "dead zone at %d+ s: %d+ s for level"))
	end)

	t.test("points go into the attack stat, so each level kills faster", function()
		local state = Model.start(Config, Sim.RULES.player)
		local before = Model.income(state)
		for _ = 1, 10 do
			for _, goal in Model.goals(state) do
				if string.find(goal.name, "^level") then
					goal.buy(state, 0)
				end
			end
		end
		t.expect(state.data.level == 11 and state.data.spent.strength == 30)
		t.expect(Model.income(state) > before, "income rises with levels")
	end)

	t.test("a dungeon run equips chest gear once and waits out its cooldown", function()
		local state = Model.start(Config, Sim.RULES.player)
		state.data.level = 3
		local function run()
			return assert(Model.goals(state)[#Model.goals(state)], "rpg model has no goals")
		end
		local first = run()
		first.buy(state, 100)
		t.expect(next(state.gear) ~= nil and state.data.dungeons.hollow_keep == 700)
		t.expect(
			run().name == "run hollow_keep" and run().cost > first.cost,
			"the next run costs the cooldown wait"
		)
	end)
end
