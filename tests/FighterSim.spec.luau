-- The fighter's economy model (tools/sim/models/fighter.luau) on the template's sample config
-- and the golden game: no dead zones, no inflation, and a first ascension inside session two.
local fs = require("@lune/fs")
local Config = require("../templates/fighter/src/shared/Config")
local Engine = require("../tools/sim/engine")
local Model = require("../tools/sim/models/fighter")
local Sim = require("../tools/sim/sim")

local function firstAscension(report: any): number?
	for _, unlock in report.unlocks do
		if string.find(unlock.goal, "^rebirth") then
			return unlock.at
		end
	end
	return nil
end

return function(t)
	local session = Sim.RULES.player.sessionMinutes * 60

	t.test("the sample fighter keeps the curve rules for a week", function()
		local report = Engine.run(Model, Config, Sim.RULES, 7)
		local breaks = Engine.breaks(report, Sim.RULES)
		t.expect(#breaks == 0, table.concat(breaks, "; "))
		local first = firstAscension(report)
		t.expect(first and first < 2 * session, tostring(first))
	end)

	t.test("the golden fighter game ascends inside session two and gear runs out late", function()
		local report = Sim.spec(fs.readFile("games/kettle-spirit-academy/spec.yaml"), 7)
		local first = firstAscension(report)
		t.expect(first and first > 300 and first < 2 * session, tostring(first))
		local lastGear = 0
		for _, unlock in report.unlocks do
			lastGear = if string.find(unlock.goal, "^gear") then unlock.at else lastGear
		end
		t.expect(lastGear > 600, "gear is a goal past the first ten minutes")
	end)

	t.test("an ascension raises training income at once, so it pays back immediately", function()
		local state = Model.start(Config, Sim.RULES.player)
		local before = Model.income(state)
		for _, goal in Model.goals(state) do
			if goal.rebirth then
				goal.buy(state)
			end
		end
		t.expect(Model.income(state) > before and state.data.ascensions == 1)
	end)
end
