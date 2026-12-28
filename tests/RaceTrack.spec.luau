-- Kite Race tracks (#1756 R1): the spline, checkpoints in order, race order, boost and draft.
local R = require("../templates/simulator/src/shared/RaceTrack")

local function p(x, y, z)
	return { x = x, y = y, z = z }
end
local SQUARE = {
	id = "sq",
	name = "Square",
	unlock = 3,
	radius = 10,
	points = { p(0, 40, 0), p(100, 40, 0), p(100, 40, 100), p(0, 40, 100) },
}

return function(t)
	t.test("the closed spline passes its points and wraps", function()
		local a, b = R.at(SQUARE, 0), R.at(SQUARE, 1)
		t.expect(a.x == 0 and a.z == 0 and b.x == 0 and b.z == 0, "starts and wraps at point 1")
		local q = R.at(SQUARE, 0.25)
		t.expect(math.abs(q.x - 100) < 1e-9 and math.abs(q.z) < 1e-9, "a quarter round is point 2")
		local len = R.length(SQUARE)
		t.expect(len > 380 and len < 460, `a 400-stud square, corners eased ({len})`)
		t.expect(
			#R.unlocked({ SQUARE }, 2) == 0 and R.unlocked({ SQUARE }, 3)[1] == "sq",
			"unlock by level"
		)
	end)

	t.test("checkpoints count only in order and inside the tube; three laps finish", function()
		local run = { lap = 1, next = 1 }
		local c1, c2 = R.checkpoint(SQUARE, 1), R.checkpoint(SQUARE, 2)
		t.expect(not R.pass(SQUARE, run, 2, c2), "no skipping ahead")
		t.expect(not R.pass(SQUARE, run, 1, p(c1.x + 11, c1.y, c1.z)), "outside the tube")
		t.expect(R.pass(SQUARE, run, 1, c1) and run.next == 2, "in order")
		for _ = 1, R.LAPS * R.CHECKPOINTS - 1 do
			R.pass(SQUARE, run, run.next, R.checkpoint(SQUARE, run.next))
		end
		t.expect(run.lap == R.LAPS + 1 and R.finished(run), "three laps")
	end)

	t.test("race order: laps, then checkpoints", function()
		t.expect(R.ahead({ lap = 2, next = 1 }, { lap = 1, next = 12 }), "more laps")
		t.expect(R.ahead({ lap = 1, next = 6 }, { lap = 1, next = 4 }), "further round")
		t.expect(
			R.ahead({ lap = 2, next = 1 }, { lap = 2, next = 12 }) == false,
			"just crossed the line is behind cp 11"
		)
	end)

	t.test(
		"rings and drafting fill the meter; a boost spends it; draft kicks in after a second",
		function()
			local m = R.fill(0, 2, 0)
			t.expect(
				math.abs(m - 2 * R.RING_FILL) < 1e-9 and R.fill(0.95, 3, 5) == 1,
				"fills, capped"
			)
			local ok, left = R.boost(0.5)
			t.expect(
				ok and math.abs(left - (0.5 - R.BOOST.cost)) < 1e-9 and not R.boost(0.1),
				"spends"
			)
			t.expect(
				R.speed(false, 0.5) == 1 and R.speed(false, 1) == 1 + R.DRAFT,
				"the slipstream"
			)
			t.expect(
				math.abs(R.speed(true, 2) - R.BOOST.speed * (1 + R.DRAFT)) < 1e-9,
				"boost and draft stack"
			)
		end
	)
end
