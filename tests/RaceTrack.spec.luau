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
		t.expect(not R.pass(SQUARE, run, 1, p(c1.x, c1.y + 11, c1.z)), "outside the tube")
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

	-- #1902 R8's pure parts: the assist's heading maths, the leash's clock and the
	-- server's plausibility bound on a client-reported path.

	t.test("bound clamps a reported step to maxD and frees a legal one", function()
		t.expect(R.bound(p(0, 0, 0), p(1, 0, 0), 5).x == 1, "a legal step passes whole")
		t.expect(R.bound(p(0, 0, 0), p(100, 0, 0), 5).x == 5, "a teleport clamps")
		t.expect(R.bound(nil, p(7, 0, 0), 5).x == 7, "the first report stands")
		local diag = R.bound(p(0, 0, 0), p(30, 40, 0), 5)
		t.expect(diag.x == 3 and diag.y == 4, "the direction keeps, scaled")
	end)

	-- The rail's pure maths (#1902 R9): the tube frame, the u advance, the offset wall
	-- and the rings' in-tube spread.
	t.test("frame gives a unit tangent and an orthogonal right/up", function()
		local f = R.frame(SQUARE, 0.125) -- mid-leg 1: the +X run
		t.expect(f.tan.x > 0.9 and math.abs(f.tan.z) < 0.1, `tangent faces +X: {f.tan.z}`)
		t.expect(f.right.z < -0.9 or f.right.z > 0.9, `right is horizontal: {f.right.z}`)
		local dot = f.up.x * f.tan.x + f.up.y * f.tan.y + f.up.z * f.tan.z
		t.expect(math.abs(dot) < 1e-6 and math.abs(f.up.y) > 0.99, "up completes the frame")
	end)

	t.test("advance steps u by speed*dt/len and wraps the loop", function()
		t.expect(math.abs(R.advance(0.5, 100, 0.25, 400) - 0.5625) < 1e-9, "a quarter-second step")
		t.expect(math.abs(R.advance(0.99, 100, 0.25, 400) - 0.0525) < 1e-9, "the loop wraps")
	end)

	t.test("clampOff walls the offset at maxR, keeping the direction", function()
		local x, y = R.clampOff(30, 40, 9) -- 50 out: pulls to (5.4, 7.2)
		t.expect(math.abs(x - 5.4) < 1e-9 and math.abs(y - 7.2) < 1e-9, "scaled to the wall")
		local a, b = R.clampOff(3, 4, 9)
		t.expect(a == 3 and b == 4, "inside, it passes")
	end)

	t.test("rings sit inside the cross-section, off the centreline", function()
		local spread = 0
		for k = 1, R.CHECKPOINTS do
			local r, c = R.ring(SQUARE, k), R.checkpoint(SQUARE, k)
			local d = math.sqrt((r.x - c.x) ^ 2 + (r.y - c.y) ^ 2 + (r.z - c.z) ^ 2)
			spread = math.max(spread, d)
			t.expect(d < SQUARE.radius * 0.45, `ring {k} stays in reach of the line`)
		end
		t.expect(spread > 1, `the rings do sit off the centre ({spread})`)
		-- A centreline bot still passes: the spec's own pass-at-checkpoint loop above.
		local run = { lap = 1, next = 1 }
		t.expect(R.pass(SQUARE, run, 1, R.checkpoint(SQUARE, 1)), "centreline passes")
	end)
end
