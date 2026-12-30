local SPECS = {
	IndexMilestones = require("./IndexMilestones.spec"),
	FactorySpec = require("./FactorySpec.spec"),
	FactoryGolden = require("./FactoryGolden.spec"),
	EconomySim = require("./EconomySim.spec"),
	Simulator = require("./Simulator.spec"),
	Scorecard = require("./Scorecard.spec"),
	KiteRushPacing = require("./KiteRushPacing.spec"),
	Inventory = require("./Inventory.spec"),
}
local passed, failed = 0, 0
for suite, spec in SPECS do
	spec({
		test = function(name, fn)
			local ok, err = pcall(fn)
			if ok then passed += 1 else failed += 1 print(`FAIL {suite}: {name}\n  {err}`) end
		end,
		expect = function(c, m) if not c then error(m or "expectation failed", 2) end end,
	})
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then error("failures") end
