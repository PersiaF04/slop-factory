local Transform = require("../packages/framework/src/Transform")

local function tier(id: string, multiplier: number, unlock: any): any
	return {
		id = id,
		name = id,
		multiplier = multiplier,
		seconds = 20,
		cooldown = 60,
		palette = { aura = "#ff8c42", hair = "#3b2f2f", eyes = "#ffe066" },
		aura = id,
		unlock = unlock,
	}
end

local CONFIG: any = {
	charge = 2,
	tiers = {
		tier("ember", 1.5, { total = 100 }),
		tier("storm", 2, { total = 500, bossLosses = 2 }),
		tier("ascended", 3, { total = 1000, milestone = "firstRaid" }),
	},
}

return function(t)
	t.test("tiers unlock once each, from total, boss losses and milestones", function()
		local state = Transform.defaults()
		t.expect(#Transform.refresh(CONFIG, state, 99) == 0)
		t.expect(Transform.refresh(CONFIG, state, 600)[1] == "ember")
		t.expect(#Transform.refresh(CONFIG, state, 600) == 0, "no repeat unlock")
		t.expect(#Transform.lose(CONFIG, state, 600) == 0, "one loss is not enough")
		t.expect(Transform.lose(CONFIG, state, 600)[1] == "storm")
		t.expect(#Transform.refresh(CONFIG, state, 5000) == 0, "ascended needs its milestone")
		t.expect(Transform.reach(CONFIG, state, "firstRaid", 5000)[1] == "ascended")
	end)

	t.test("a locked or unknown tier never starts", function()
		local state = Transform.defaults()
		local ok, why = Transform.start(CONFIG, state, "ember", 10)
		t.expect(not ok and why == "locked")
		ok, why = Transform.start(CONFIG, state, "nope", 10)
		t.expect(not ok and why == "unknown tier")
		t.expect(state.at == 0 and state.tier == nil)
	end)

	t.test("charge, form, cooldown, ready; multiplier only in the form", function()
		local state = Transform.defaults()
		Transform.refresh(CONFIG, state, 100)
		t.expect(Transform.start(CONFIG, state, "ember", 100))
		t.expect(Transform.phase(CONFIG, state, 101) == "charge")
		t.expect(Transform.multiplier(CONFIG, state, 101) == 1)
		t.expect(Transform.phase(CONFIG, state, 102) == "form")
		t.expect(Transform.multiplier(CONFIG, state, 110) == 1.5)
		t.expect(Transform.phase(CONFIG, state, 122) == "cooldown")
		t.expect(Transform.multiplier(CONFIG, state, 122) == 1)
		local ok, why = Transform.start(CONFIG, state, "ember", 150)
		t.expect(not ok and why == "busy", "no restart while cooling down")
		t.expect(Transform.phase(CONFIG, state, 182) == "ready")
		t.expect(Transform.start(CONFIG, state, "ember", 182))
	end)

	t.test("a clock behind the start cannot restart it", function()
		local state = Transform.defaults()
		Transform.refresh(CONFIG, state, 100)
		t.expect(Transform.start(CONFIG, state, "ember", 100))
		t.expect(Transform.multiplier(CONFIG, state, 50) == 1)
		local ok, why = Transform.start(CONFIG, state, "ember", 50)
		t.expect(not ok and why == "busy")
	end)

	t.test("check wants 3+ tiers, unique ids, rising multipliers, positive times", function()
		t.expect(#Transform.check(CONFIG) == 0)
		local bad: any = { charge = 0, tiers = { tier("a", 2, {}), tier("a", 1, {}) } }
		bad.tiers[1].seconds = 0
		local errors = table.concat(Transform.check(bad), "\n")
		for _, want in { "at least 3", "charge", "duplicate a", "must beat", "seconds" } do
			t.expect(string.find(errors, want, 1, true), `missing error: {want}`)
		end
	end)
end
