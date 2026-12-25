-- The tame economy model (#295): the sample game's week has no dead zones, no runaway
-- inflation and a first release (the prestige) inside the first session; without the
-- blessing cap the bond rate compounds and the sim catches it.
local fs = require("@lune/fs")
local Engine = require("../tools/sim/engine")
local Rules = require("../templates/tame/src/shared/Rules")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

local TEXT = fs.readFile("games/tame-a-glimmer/spec.yaml")

return function(t)
	t.test("tame-a-glimmer: a week of play keeps the curve rules", function()
		local report, breaks = Sim.spec(TEXT, 7)
		t.expect(#breaks == 0, table.concat(breaks, "; "))
		local first = tonumber(string.match(report.firstRebirth or "", "^%d+"))
		t.expect(first and first < 30 * 60, `first release at {report.firstRebirth}`)
	end)

	t.test("uncapped blessings compound into runaway inflation", function()
		local cap = Rules.MAX_BLESSINGS
		Rules.MAX_BLESSINGS = math.huge
		local spec = Spec.parse(TEXT, "tame")
		local ok, report = pcall(Engine.run, Sim.MODELS.tame, spec, Sim.RULES, 2)
		Rules.MAX_BLESSINGS = cap
		t.expect(ok, report)
		local growth = report.dailyIncome[2] / report.dailyIncome[1]
		t.expect(growth > 10, `day-2 income x{growth}`)
	end)
end
