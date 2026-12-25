-- The grow economy model (#295): the restock caps how many beds a seed keeps busy, a found
-- index set raises the crop's worth, and Moonpetal Patch keeps the curve for a week: its seed
-- ladder fills the plot with no dead zone and compost keeps a buy in reach after that.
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

	t.test("moonpetal-patch keeps the curve: the seed ladder, then compost", function()
		local report, breaks = Sim.spec(TEXT, 7)
		t.expect(#breaks == 0, table.concat(breaks, "; "))
		local composts = 0
		for _, unlock in report.unlocks do
			composts += if string.find(unlock.goal, "^compost") then 1 else 0
		end
		t.expect(composts > 50, `compost keeps a buy in reach on a full plot ({composts})`)
	end)

	t.test("compost needs a full plot, costs more each level and lifts every sale", function()
		local Economy = require("../packages/framework/src/Economy")
		local Rules = require("../templates/grow/src/shared/Rules")
		local economy, data = Economy.new(spec.currencies), Rules.defaults(spec)
		data.currencies.Coins = 1500
		t.expect(
			Rules.compostCost(spec, data) == nil and not Rules.addCompost(spec, economy, "p", data)
		)
		data.extraSlots = spec.expansion.slots * spec.expansion.max
		local plain = Rules.value(spec, { seed = "glowbean" }, data)
		t.expect(
			Rules.addCompost(spec, economy, "p", data) and Rules.compostCost(spec, data) == 1000
		)
		t.expect(data.compost == 1 and data.currencies.Coins == 1000)
		t.expect(
			not Rules.addCompost(
				spec,
				economy,
				"p",
				{ currencies = { Coins = 0 }, compost = 1, extraSlots = 12 }
			),
			"broke"
		)
		t.expect(Rules.value(spec, { seed = "glowbean" }, data) == math.floor(plain * 1.1))
	end)
end
