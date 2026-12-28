-- Sovereign Raid phases (#1756 A1): order, beams, gear carrying, the core, MVPs.
local R = require("../templates/simulator/src/shared/RaidPhases")

return function(t)
	t.test("shields, then gears, then the core", function()
		t.expect(
			R.after("shields") == "gears" and R.after("gears") == "core" and R.after("core") == nil,
			"order"
		)
	end)

	t.test("beams sweep evenly; a crowd gets a third", function()
		t.expect(R.beams(4) == 2 and R.beams(8) == 3, "crowd beam")
		t.expect(R.beam(1, 2, 0) == 0 and R.beam(2, 2, 0) == 180, "spaced")
		t.expect(R.beam(1, 2, 2) == 2 * R.BEAM_SPEED, "sweeps")
		t.expect(R.swept(5, 4, 0) and not R.swept(90, 4, 0), "inside and outside the arc")
		t.expect(R.swept(355, 4, 0), "the arc wraps through 0")
	end)

	t.test("one core at a time; a beam knocks it loose; full cannons arm", function()
		local g = R.gears()
		t.expect(R.pickup(g, "ana") and not R.pickup(g, "ana"), "one at a time")
		t.expect(R.drop(g, "ana") and not R.deliver(g, "ana", 1, 4), "dropped: nothing to deliver")
		local need = R.cores(4)
		t.expect(need == 3, "2 + one per 4 raiders")
		for c = 1, R.CANNONS do
			for _ = 1, need do
				R.pickup(g, "ana")
				t.expect(R.deliver(g, "ana", c, 4), "delivered")
			end
		end
		R.pickup(g, "ana")
		t.expect(
			not R.deliver(g, "ana", 1, 4) and not R.deliver(g, "ana", 9, 4),
			"full cannon; no cannon 9"
		)
		t.expect(R.armed(g, 4), "armed")
	end)

	t.test("the core scales with raiders and practice halves it; MVPs by phase", function()
		t.expect(R.coreHp(5, false) == 300 and R.coreHp(5, true) == 150, "hp")
		local stats =
			{ a = { taps = 50, cores = 1, damage = 10 }, b = { taps = 20, cores = 4, damage = 90 } }
		t.expect(
			R.mvp("shields", stats) == "a"
				and R.mvp("gears", stats) == "b"
				and R.mvp("core", stats) == "b",
			"by measure"
		)
		t.expect(R.mvp("core", { a = { damage = 0 } }) == nil, "no MVP without a contribution")
	end)
end
