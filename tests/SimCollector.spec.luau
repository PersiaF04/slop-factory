-- The collector economy model (#295): onboarding's guarantee places the cheapest priced
-- character, a belt goal waits for its character to roll without losing the Cash earned
-- meanwhile, and Goofball Heist's week holds the curve: rebirth tiers keep pace with the
-- rising rebirth cost.
local fs = require("@lune/fs")
local Engine = require("../tools/sim/engine")
local Model = require("../tools/sim/models/collector")
local Sim = require("../tools/sim/sim")
local Spec = require("../tools/factory/spec")

local TEXT = fs.readFile("games/goofball-heist/spec.yaml")

return function(t)
	local spec = assert(Spec.parse(TEXT, "collector"))

	t.test("onboarding places the cheapest priced character, which earns", function()
		local state = Model.start(spec, {})
		local _, item = next(state.data.inventory)
		t.expect(item.id == "wobblesock" and item.equipped, `placed {item.id}`)
		t.expect(Model.income(state) == 2, `earns {Model.income(state)}/s`)
		t.expect(state.data.found.wobblesock, "in the index")
	end)

	t.test("a belt goal spends only the price; the wait for the roll is kept", function()
		local state = Model.start(spec, {})
		state.balance = 1000
		for _, goal in Model.goals(state) do
			if goal.name == "buy pickle_pharaoh" then
				-- Rare 25/100, one of three: a roll every 3 s shows it every 36 s, at 2 Cash/s.
				t.expect(goal.cost == 1000 + 72, `cost {goal.cost}`)
				state.balance -= goal.cost
				goal.buy(state)
			end
		end
		t.expect(state.balance == 600, `balance {state.balance}`)
	end)

	t.test("a full base replaces its weakest; rebirth restarts on the free character", function()
		local report = Engine.run(Model, spec, Sim.RULES, 1)
		local seen = {}
		for _, unlock in report.unlocks do
			seen[unlock.goal] = true
		end
		for _, name in { "buy toastronaut", "buy moon_muffin", "rebirth 1", "rebirth 2" } do
			t.expect(seen[name], `{name} reached on day 1`)
		end
		t.expect(#report.paybacks > 0 and report.paybacks[1] < 1800, "rebirth 1 pays back")
	end)

	t.test("goofball-heist holds the curve for 7 days, tiers bought as they open", function()
		t.expect(not Sim.RULES.pendingLift["goofball-heist"], "no longer pending")
		local report, breaks = Sim.spec(TEXT, 7)
		t.expect(#breaks == 0, table.concat(breaks, "; "))
		local seen = {}
		for _, unlock in report.unlocks do
			seen[unlock.goal] = seen[unlock.goal] or unlock.at
		end
		t.expect(seen["rebirth 5"] < seen["buy waffle_knight"], "waffle knight after rebirth 5")
		t.expect(seen["rebirth 15"] < seen["buy gummy_golem"], "gummy golem after rebirth 15")
	end)
end
