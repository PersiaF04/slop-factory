-- The grow economy model (#295): the restock caps how many beds a seed keeps busy, a found
-- index set raises the crop's worth, and Moonpetal Patch's week shows the gaps its lift must
-- close (the wait for the first Dewmelon, and nothing left to buy once the plot is full).
local fs = require("@lune/fs")
local Engine = require("../tools/sim/engine")
local Model = require("../tools/sim/models/grow")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

local TEXT = fs.readFile("games/moonpetal-patch/spec.yaml")

return function(t)
	local spec = assert(Spec.parse(TEXT, "grow"))

	t.test("onboarding's first seed earns, and the restock caps a seed's beds", function()
		local state = Model.start(spec, {})
		local first = Model.income(state)
		t.expect(first > 0, `first bed earns {first}/s`)
		state.beds = { "glowbean", "glowbean", "glowbean", "glowbean" }
		-- Glowbean: 8 a restock (300 s), 60 s to grow, so 1.6 beds stay busy.
		t.expect(math.abs(Model.income(state) - first * 1.6) < 1e-9, "glowbean beds capped")
	end)

	t.test("a found index set sells for the set bonus", function()
		local state = Model.start(spec, {})
		local before = Model.income(state)
		for _, key in { "glowbean/Plain", "glowbean/Shimmering", "glowbean/Giant" } do
			state.data.index[key] = true
		end
		t.expect(Model.income(state) > before, "set bonus raises the bed's worth")
	end)

	t.test("goals plant, replant for a better seed and expand the plot", function()
		local report = Engine.run(Model, spec, Sim.RULES, 2)
		local seen = {}
		for _, unlock in report.unlocks do
			seen[unlock.goal] = true
		end
		for _, name in { "plant glowbean", "plant dewmelon", "replant starroot", "expand 4" } do
			t.expect(seen[name], `{name} reached by day 2`)
		end
	end)

	t.test("moonpetal-patch waits on its lift: early dead zone, then nothing left", function()
		local rules = Sim.RULES
		t.expect(rules.pendingLift["moonpetal-patch"], "listed in pendingLift")
		local _, breaks = Sim.spec(TEXT, 7)
		local text = table.concat(breaks, "; ")
		t.expect(string.find(text, "for plant dewmelon", 1, true), text)
		t.expect(string.find(text, "forever for nothing left", 1, true), text)
	end)
end
