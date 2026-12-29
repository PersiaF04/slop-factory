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

	t.test("checkpoints count only in order and inside the tube; LAPS laps finish", function()
		local run = { lap = 1, next = 1 }
		local c1, c2 = R.checkpoint(SQUARE, 1), R.checkpoint(SQUARE, 2)
		t.expect(not R.pass(SQUARE, run, 2, c2), "no skipping ahead")
		t.expect(not R.pass(SQUARE, run, 1, p(c1.x + 11, c1.y, c1.z)), "outside the tube")
		t.expect(R.pass(SQUARE, run, 1, c1) and run.next == 2, "in order")
		for _ = 1, R.LAPS * R.CHECKPOINTS - 1 do
			R.pass(SQUARE, run, run.next, R.checkpoint(SQUARE, run.next))
		end
		t.expect(run.lap == R.LAPS + 1 and R.finished(run), "LAPS laps")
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

	t.test("origin: the tube is world studs, one helper for course, flyer and server", function()
		-- #1756: a cross-map course threads the real islands, so the frame is the world
		-- itself (the pad-yawed frame of #1902 R4 only fit a ~900-stud loop).
		local pad = { CFrame = roblox.CFrame.new(458, 100.5, 500) * roblox.CFrame.Angles(0, 1, 0) }
		local w = R.origin(pad, roblox.CFrame) * roblox.Vector3.new(250, 490, 600)
		t.expect(w.X == 250 and w.Y == 490 and w.Z == 600, "a point maps to itself")
		-- The three tube sites call the one helper, so they can never disagree; World's
		-- lane set-pieces keep their own pad frame.
		for _, path in
			{
				"templates/simulator/src/client/RaceCourse.luau",
				"templates/simulator/src/client/RaceFly.luau",
				"templates/simulator/src/server/init.server.luau",
			}
		do
			local src = fs.readFile(path)
			t.expect(src:match("%.origin%(") ~= nil, `{path} builds the tube off RaceTrack.origin`)
		end
	end)

	t.test("cap bounds the run and offSpline measures off the centreline (#1902 R5)", function()
		t.expect(R.cap(SQUARE) == 60, "a tiny track's cap floors at a minute")
		-- A cross-map lap (#1756: a 250-stud square no longer measures a real lap): 6,000
		-- studs at SPEED, capped at half again.
		local big = {
			id = "big",
			name = "Big",
			unlock = 1,
			radius = 18,
			points = { p(0, 40, 0), p(1500, 40, 0), p(1500, 40, 1500), p(0, 40, 1500) },
		}
		local race = R.LAPS * R.length(big) / R.SPEED
		t.expect(
			math.abs(R.cap(big) - 1.5 * race) < 1e-6,
			`the cap scales with the lap ({R.cap(big)})`
		)
		t.expect(R.offSpline(SQUARE, p(0, 40, 0)) < 1e-6, "on the line reads zero")
		t.expect(math.abs(R.offSpline(SQUARE, p(0, 50, 0)) - 10) < 0.5, "ten studs up reads ten")
		t.expect(R.offSpline(SQUARE, p(500, 40, 500)) > 400, "far away reads far")
		-- A long lap (#1756's cross-map course): the leash's coarse 48 samples sit ~120 studs
		-- apart here, yet on the line must still read on the line, not half a sample off.
		local long = table.clone(big)
		long.points = { p(0, 40, 0), p(1500, 40, 0), p(1500, 40, 1500), p(0, 40, 1500) }
		local mid = R.at(long, 0.37)
		local on = R.offSpline(long, mid, 48)
		t.expect(on < 1, `on a long lap the line reads zero ({on})`)
		local up = R.offSpline(long, p(mid.x, mid.y + 30, mid.z), 48)
		t.expect(math.abs(up - 30) < 1, `thirty up reads thirty ({up})`)
	end)

	t.test("the course clears NextIsland's volume (#1902 R6)", function()
		-- spec.yaml's arcade shift; the pad poses at (-PLAZA/2 - 12, 0.5, 0) locally. The
		-- course is world studs now (#1756); origin still maps it, as the three sites do.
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
end
