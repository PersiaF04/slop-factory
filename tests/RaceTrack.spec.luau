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
			-- u=0 is the spline's first point; the yawed mouth sits 140 out and 200 up
			-- (R7: 60 clipped the hub's decor — lifted into open sky).
			local w = origin * v(0, 40, 0)
			t.expect(
				math.abs(w.X - -182) < 1e-4
					and math.abs(w.Y - 240.5) < 1e-4
					and math.abs(w.Z) < 1e-4,
				`checkpoint 1 lands west of the pad ({w.X}, {w.Y}, {w.Z})`
			)
			local ahead = origin * v(100, 40, 0)
			t.expect(ahead.X < -240, "track +x runs away from the plaza, not over the obby stairs")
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

	t.test("the course clears NextIsland's volume (#1902 R6)", function()
		-- spec.yaml's arcade shift; the pad poses at (-PLAZA/2 - 12, 0.5, 0) locally.
		local spec = fs.readFile("games/kite-rush/spec.yaml")
		t.expect(spec:match("x: 500") ~= nil, "the arcade shift this box is derived from")
		local pad = { CFrame = roblox.CFrame.new(500 - 42, 100.5, 500) }
		local origin = R.origin(pad, roblox.CFrame)
		local world = table.clone(require("../templates/simulator/src/shared/RaceTracks")[1])
		world.points = {}
		-- Transform the meadow loop into the world like the three call sites do.
		for i, q in require("../templates/simulator/src/shared/RaceTracks")[1].points do
			local w = origin * roblox.Vector3.new(q.x, q.y, q.z)
			world.points[i] = { x = w.X, y = w.Y, z = w.Z }
		end
		-- NextIsland: shift(500,100,500) * (0,150,-160) -> base (500,250,340); the rim
		-- disc spans 52 across, posts/lintel reach ~22 up, the underside ~12 down.
		local lo, hi = p(474, 235, 314), p(526, 280, 366)
		local function boxDist(q)
			local dx = math.max(lo.x - q.x, q.x - hi.x, 0)
			local dy = math.max(lo.y - q.y, q.y - hi.y, 0)
			local dz = math.max(lo.z - q.z, q.z - hi.z, 0)
			return math.sqrt(dx * dx + dy * dy + dz * dz)
		end
		local nearest = math.huge
		for i = 0, 199 do
			nearest = math.min(nearest, boxDist(R.at(world, i / 200)))
		end
		t.expect(nearest > world.radius, `the tube's wall clears the island ({nearest} studs)`)
	end)

	t.test("nearestU finds the closest spline sample (#1902 R9)", function()
		t.expect(R.nearestU(SQUARE, p(0, 40, 0)) < 0.02, "on point 1 reads u≈0")
		local u = R.nearestU(SQUARE, p(50, 40, 0))
		t.expect(u > 0.1 and u < 0.4, `mid-leg reads mid-u ({u})`)
		t.expect(math.abs(R.at(SQUARE, u).x - 50) < 20, "the u maps back near the point")
	end)

	t.test("blend rotates a heading at most maxAngle and re-normalizes (#1902 R9)", function()
		local dir, want = p(1, 0, 0), p(0, 1, 0)
		local half = R.blend(dir, want, math.pi / 4) -- 45° of the 90° gap
		t.expect(math.abs(half.x - half.y) < 0.05, "half-way splits the turn")
		local m = math.sqrt(half.x ^ 2 + half.y ^ 2 + half.z ^ 2)
		t.expect(math.abs(m - 1) < 1e-4, "the blend stays unit")
		local full = R.blend(dir, want, math.pi) -- the budget covers the whole gap
		t.expect(full.y > 0.999, "a big budget lands on the target")
		t.expect(R.blend(dir, dir, 0.1).x == 1, "aligned headings pass through")
	end)

	t.test("leashed accumulates past the radius and trips after the delay (#1902 R9)", function()
		local offFor, snap = R.leashed(0, 40, 36, 0.1, 1.5)
		t.expect(offFor == 0.1 and not snap, "drifting counts up, not yet")
		offFor, snap = R.leashed(1.45, 40, 36, 0.1, 1.5)
		t.expect(offFor > 1.5 and snap, "1.5 s out snaps")
		offFor, snap = R.leashed(1.4, 20, 36, 0.1, 1.5)
		t.expect(offFor == 0 and not snap, "back inside the tube resets")
	end)

	t.test("boundedStep clamps a reported teleport, keeps direction (#1902 R9)", function()
		local p2 = R.boundedStep(p(0, 0, 0), p(100, 0, 0), 15)
		t.expect(
			math.abs(p2.x - 15) < 1e-6 and p2.y == 0 and p2.z == 0,
			"a 100-stud jump reports 15"
		)
		t.expect(R.boundedStep(p(0, 0, 0), p(3, 4, 0), 10).x == 3, "inside the bound passes")
		local v3 = R.boundedStep({ X = 0, Y = 0, Z = 0 }, { X = 100, Y = 0, Z = 0 }, 15)
		t.expect(v3.x == 15, "Vector3 fields read the same")
	end)
end
