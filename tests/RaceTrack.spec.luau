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
		t.expect(
			not R.pass(SQUARE, run, 1, p(c1.x, c1.y + 45, c1.z)),
			"outside the scaled capture disc"
		)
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
		local race = R.LAPS * R.length(big) / R.speedOf(big)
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
		-- (#1756) the pad rides the plaza's west edge out as the plaza grows (60 -> 108).
		local World = require("../templates/simulator/src/server/World")
		local pad = { CFrame = roblox.CFrame.new(500 - (World.PLAZA / 2 + 12), 100.5, 500) }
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

	-- Free flight's pure rules (#1902 R10): the stray/return clock, wrong-way,
	-- missed rings, the idle nudge and the flyover shots.
	t.test("frame gives a unit tangent and an orthogonal right/up", function()
		local f = R.frame(SQUARE, 0.125) -- mid-leg 1: the +X run
		t.expect(f.tan.x > 0.9 and math.abs(f.tan.z) < 0.1, `tangent faces +X: {f.tan.z}`)
		local dot = f.up.x * f.tan.x + f.up.y * f.tan.y + f.up.z * f.tan.z
		t.expect(math.abs(dot) < 1e-6 and math.abs(f.up.y) > 0.99, "up completes the frame")
	end)

	t.test("stray is 6 radii off the tube or 250 studs from the ring", function()
		local ring = R.ring(SQUARE, 1)
		t.expect(not R.stray(SQUARE, R.at(SQUARE, 0.5), ring), "on-course is fine")
		t.expect(not R.stray(SQUARE, p(50, 40, 20), ring), "near the tube is fine") -- the centre is 62.5 off
		t.expect(R.stray(SQUARE, p(50, 40, 50), ring), "the loop's hollow centre strays")
		t.expect(R.stray(SQUARE, p(50, 40, 200), ring), "far off the tube")
		t.expect(R.stray(SQUARE, p(300, 40, 5), ring), "far from the ring")
	end)

	t.test("seat parks behind the gate's plane, aimed through it (#1902 R11)", function()
		-- Hands-off must count the pass: the seat's centre is ahead along the gate
		-- normal ~SEAT_BACK studs, and the ring sits inside the tube so a straight
		-- on-course flight crosses the plane inside its capture disc.
		for k = 1, R.CHECKPOINTS do
			local s, c = R.seat(SQUARE, k), R.ring(SQUARE, k)
			local f = R.frame(SQUARE, (k - 1) / R.CHECKPOINTS)
			local dx, dy, dz = c.x - s.x, c.y - s.y, c.z - s.z
			local along = dx * f.tan.x + dy * f.tan.y + dz * f.tan.z -- centre ahead on the normal
			t.expect(along > 20, `seat {k} sits well behind the gate's plane ({along})`)
			local d = math.sqrt(dx * dx + dy * dy + dz * dz)
			t.expect(d > 40 and d < 95, `~SEAT_BACK studs before the gate ({d})`)
			t.expect(
				R.offSpline(SQUARE, c) < SQUARE.radius * R.RING_SCALE,
				`ring {k} stays inside the scaled gate's reach of the tube`
			)
		end
	end)

	t.test("returnIn holds three seconds of stray, then snaps", function()
		local snap, for_ = R.returnIn(true, 0, 1.0)
		t.expect(not snap and for_ == 1.0, "one second stray warns")
		snap, for_ = R.returnIn(true, for_, 2.1)
		t.expect(snap, "3.1 s stray respawns")
		t.expect(R.returnIn(false, 1, 1) == false, "back on course resets")
	end)

	t.test("wrongWay only fires more than 110 degrees off the ring (#1902 R12)", function()
		local ahead = p(0, 0, -100)
		t.expect(R.wrongWay(p(0, 0, -1), p(0, 0, 100)), "facing away")
		t.expect(not R.wrongWay(p(0, 0, -1), ahead), "facing toward")
		t.expect(not R.wrongWay(p(1, 0, 0), p(0, 0, -100)), "nearly across is fine")
		-- ~100 degrees off (cos ~ -0.17) is forgiven; ~130 degrees (cos ~ -0.64) flags.
		t.expect(not R.wrongWay(p(0.985, 0, 0.17), ahead), "a wide bank stays forgiven")
		t.expect(R.wrongWay(p(0.64, 0, 0.77), ahead), "past 110 degrees flags")
	end)

	t.test("missed needs past the plane AND outside the capture disc (#1902 R12)", function()
		local c1 = R.ring(SQUARE, 1)
		local f1 = R.frame(SQUARE, 0)
		local R_ = SQUARE.radius * R.RING_SCALE
		local past = p(c1.x + f1.tan.x * R_ * 2, c1.y + f1.tan.y * R_ * 2, c1.z + f1.tan.z * R_ * 2)
		t.expect(R.missed(SQUARE, 1, past), "past and away")
		-- Past the plane but still inside the disc: a clipped gate edge isn't a miss.
		local edge = p(
			c1.x + f1.tan.x * 2 + f1.right.x * R_ * 0.8,
			c1.y + f1.tan.y * 2 + f1.right.y * R_ * 0.8,
			c1.z + f1.tan.z * 2 + f1.right.z * R_ * 0.8
		)
		t.expect(not R.missed(SQUARE, 1, edge), "past the plane inside the disc is not a miss")
		t.expect(not R.missed(SQUARE, 1, c1), "at the gate is not a miss")
		local short = p(c1.x - f1.tan.x * 15, c1.y - f1.tan.y * 15, c1.z - f1.tan.z * 15)
		t.expect(not R.missed(SQUARE, 1, short), "still approaching")
	end)

	t.test("mouseTurn: deadzone, proportional, capped (#1902 R12)", function()
		t.expect(R.mouseTurn(0, 2) == 0 and R.mouseTurn(R.TURN_DZ * 0.9, 2) == 0, "deadzone")
		local half = R.mouseTurn(0.12 + 0.88 * 0.5, 2)
		t.expect(math.abs(half - 1) < 1e-9, `midway offset is half the cap ({half})`)
		t.expect(R.mouseTurn(1, 2) == 2 and R.mouseTurn(5, 2) == 2, "clamped at the cap")
		t.expect(R.mouseTurn(-1, 2) == -2, "the sign steers")
		t.expect(math.abs(R.mouseTurn(0.5, 1.4) - 1.4 * (0.5 - 0.12) / 0.88) < 1e-9, "proportional")
	end)

	t.test("stickDecay springs the mouse's virtual stick to zero (#1902 R13)", function()
		local x, y = R.stickDecay(0.8, 0.6, 4, 0.1)
		t.expect(x ~= nil and x > 0 and x < 0.8 and y > 0 and y < 0.6, "decays toward zero")
		t.expect(
			math.abs(math.sqrt(x * x + y * y) - (1 - 0.4)) < 1e-9,
			"the magnitude drops by rate*dt"
		)
		x, y = R.stickDecay(0.3, 0, 4, 0.1)
		t.expect(x == 0 and y == 0, "inside one step snaps home")
		x, y = R.stickDecay(0, 0, 4, 0.1)
		t.expect(x == 0 and y == 0, "zero input stays zero: no sustained turn")
	end)

	t.test("every circuit is steerable at its own speed (#1902 R13)", function()
		-- >= 1.2 s between consecutive gates and the worst inter-ring turn needs
		-- <= 0.8 x the 2 rad/s yaw cap. At a flat 130 the hand-made ~900-stud lap
		-- failed both (60-90-stud gaps, 60-90 deg turns — the ~5 s hands-off
		-- loop); vast generated laps set their own `speed`.
		local tracks = require("../templates/simulator/src/shared/RaceTracks")
		for _, tr in tracks do
			local speed = tr.speed or R.SPEED_DEFAULT
			local gap = R.length(tr) / R.CHECKPOINTS
			local secs = gap / speed
			t.expect(secs >= 1.2, `{tr.id}: {secs} s between rings at {speed}`)
			local worst = 0
			for k = 1, R.CHECKPOINTS do
				local a = R.frame(tr, (k - 1) / R.CHECKPOINTS).tan
				local b = R.frame(tr, k / R.CHECKPOINTS).tan
				local dot = math.clamp(a.x * b.x + a.y * b.y + a.z * b.z, -1, 1)
				worst = math.max(worst, math.acos(dot))
			end
			t.expect(
				worst / secs <= 0.8 * 2.0,
				`{tr.id}: needs {worst / secs} rad/s of the 2 rad/s cap`
			)
			if tr.speed == nil then
				t.expect(
					gap / R.SPEED < 1.2,
					`{tr.id}: fails the gap rule at 130 — why speed is per-track`
				)
			end
		end
	end)

	t.test("steer turns at most the asked radians toward the goal", function()
		local flat = R.steer(p(0, 0, -1), p(0, 0, 1), 0.5)
		local snap = R.steer(p(0, 0, -1), p(0, 1, 0), 2)
		t.expect(-flat.z > 0.87 and -flat.z < 0.89, `half a radian in: {flat.z}`) -- cos(0.5) = .878
		t.expect(snap.y == 1 and snap.z == 0, "within reach, it lands on the goal")
		t.expect(R.steer(p(0, 0, -1), p(0, 0, -1), 0.01).z == -1, "a degenerate goal stays")
	end)

	t.test("flyover shots ride above the spline looking down-course", function()
		local shots = R.flyover(SQUARE, 8, 24)
		t.expect(#shots == 8, "a shot per slice")
		local e0 = shots[1].eye
		t.expect(e0.y > 40 + 20, `lifted above the spline: {e0.y}`)
		local d = (shots[2].look.x - shots[1].eye.x) ^ 2 + (shots[2].look.z - shots[1].eye.z) ^ 2
		t.expect(d > 100, "each shot looks down-course")
	end)

	t.test(
		"chaseLook rides the heading; the ring nudges only inside its cone (#1902 R11)",
		function()
			local at, d = p(0, 40, 0), p(0, 0, -1)
			local straight = R.chaseLook(at, d, p(0, 40, -60)) -- dead ahead
			t.expect(straight.z == -40 and straight.y == 40, "40 studs along the heading")
			local biased = R.chaseLook(at, d, p(0, 50, -60)) -- inside the cone, above
			t.expect(biased.y > 40 and biased.y < 42, `a ~15% lift: {biased.y}`)
			t.expect(biased.z < -39.9 and biased.z > -40.1, `still ~40 ahead: {biased.z}`)
			local behind = R.chaseLook(at, d, p(0, 40, 60)) -- outside the cone
			t.expect(behind.z == -40 and behind.y == 40, "a ring off the cone pulls nothing")
		end
	)

	t.test("rings spread inside the scaled gate disc (#1902 R12)", function()
		local spread = 0
		for k = 1, R.CHECKPOINTS do
			local r, c = R.ring(SQUARE, k), R.checkpoint(SQUARE, k)
			local d = math.sqrt((r.x - c.x) ^ 2 + (r.y - c.y) ^ 2 + (r.z - c.z) ^ 2)
			spread = math.max(spread, d)
			t.expect(d < SQUARE.radius * R.RING_SCALE * 0.7, `ring {k} stays in the gate's disc`)
		end
		t.expect(spread > 1, `the rings do sit off the centre ({spread})`)
		-- A centreline bot still passes: the spec's own pass-at-checkpoint loop above.
		local run = { lap = 1, next = 1 }
		t.expect(R.pass(SQUARE, run, 1, R.checkpoint(SQUARE, 1)), "centreline passes")
		-- Drawn radius == capture radius == radius x RING_SCALE, on one source —
		-- and the gate is at least three kite spans wide on the real track.
		local real = require("../templates/simulator/src/shared/RaceTracks")[1]
		local gate = real.radius * R.RING_SCALE
		t.expect(gate >= 3 * 12, `the capture disc clears three 12-stud spans ({gate})`)
		local course = fs.readFile("templates/simulator/src/client/RaceCourse.luau")
		t.expect(
			course:find("track.radius * S.RING_SCALE", 1, true) ~= nil,
			"RaceCourse draws the ring at the capture radius"
		)
	end)
end
