-- Kite Race tracks (#1756 R1): the spline, checkpoints in order, race order, boost and draft.
local R = require("../templates/simulator/src/shared/RaceTrack")
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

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

	t.test(
		"origin: one transform maps checkpoint 1 for course, flyer and server (#1902 R4)",
		function()
			local cf = roblox.CFrame
			-- World.race's pad: identity rotation at the plaza's west edge.
			local pad = { CFrame = cf.new(-42, 0.5, 0) }
			local origin = R.origin(pad, cf)
			local v = roblox.Vector3.new
			-- u=0 is the spline's first point; the yawed mouth sits 40 out and 60 up.
			local w = origin * v(0, 40, 0)
			t.expect(
				math.abs(w.X - -82) < 1e-4 and math.abs(w.Y - 100.5) < 1e-4 and math.abs(w.Z) < 1e-4,
				`checkpoint 1 lands west of the pad ({w.X}, {w.Y}, {w.Z})`
			)
			local ahead = origin * v(100, 40, 0)
			t.expect(ahead.X < -140, "track +x runs away from the plaza, not over the obby stairs")
			-- The three rebuild sites call the one helper, so they can never disagree.
			for _, path in
				{
					"templates/simulator/src/client/RaceCourse.luau",
					"templates/simulator/src/client/RaceFly.luau",
					"templates/simulator/src/server/World.luau",
				}
			do
				local src = fs.readFile(path)
				t.expect(
					src:match("%.origin%(pad") ~= nil,
					`{path} builds the course off RaceTrack.origin`
				)
			end
		end
	)

	t.test("cap bounds the run and offSpline measures off the centreline (#1902 R5)", function()
		t.expect(R.cap(SQUARE) == 60, "a tiny track's cap floors at a minute")
		local big = {
			id = "big",
			name = "Big",
			unlock = 1,
			radius = 18,
			points = { p(0, 40, 0), p(250, 40, 0), p(250, 40, 250), p(0, 40, 250) },
		}
		t.expect(R.cap(big) > 100, `the cap scales with the lap ({R.cap(big)})`)
		t.expect(R.offSpline(SQUARE, p(0, 40, 0)) < 1e-6, "on the line reads zero")
		t.expect(math.abs(R.offSpline(SQUARE, p(0, 50, 0)) - 10) < 0.5, "ten studs up reads ten")
		t.expect(R.offSpline(SQUARE, p(500, 40, 500)) > 400, "far away reads far")
	end)
end
