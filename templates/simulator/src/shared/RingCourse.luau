--!strict
-- Ring Rush courses (#1756 G1): step into the start hoop and fly a string of RINGS rings against
-- a START-second clock; each ring passed adds BONUS seconds, a pass through the inner circle
-- adds PERFECT more and keeps the combo, and skipping a ring breaks it. A course is generated
-- from (seed, difficulty), so the server, the client and the Atlas (§4) share it from two
-- numbers: harder courses turn sharper, climb more, shrink their rings and set some moving.
local rng = require("./Seeded")

local RingCourse = {}

-- #1756 upscale: 40 rings 50 apart in a 20..200 band (was 20, 38, 20..120): ~2,000 studs of
-- course, 2.6x the length and 4x+ the sky box. The clock keeps its old shape (tests/RingCourse):
RingCourse.RINGS = 40
RingCourse.START = 37 -- seconds at the start hoop: a 2x-slow line runs dry by ring ~30, so time can win
RingCourse.BONUS = 1.65 -- seconds a ring adds (a clean ring takes ~1.4 s; the old 1.25 for 1.05)
RingCourse.PERFECT = 0.65 -- more seconds for the inner circle (scaled with BONUS)
RingCourse.GAP = 50 -- studs between rings
RingCourse.BAND = { 20, 200 } -- the sky band the rings climb in, studs above the start hoop
RingCourse.SPEED = 36 -- the starter kite's glide (Rules): star times come from it
RingCourse.INNER = 0.35 -- the perfect circle, as a share of the radius
RingCourse.STARS = { 1.15, 1.4 } -- 3 and 2 stars: within this many times the clean line

export type Ring = { x: number, y: number, z: number, r: number, sway: number?, period: number? }
export type Course = { rings: { Ring }, stars: { number } } -- stars: seconds for 3, 2 (1 = finish)
export type Run = { next: number, combo: number, perfect: number, left: number }

-- A course in studs from the start hoop (at the origin, facing +z). Difficulty 1..10.
function RingCourse.course(seed: number, difficulty: number): Course
	local d = math.clamp(difficulty, 1, 10)
	local r = rng(seed + d * 7919)
	local turn, climb = math.rad(8 + 5 * d), 4 + 3 * d -- the most a ring can bend, in yaw and studs
	local heading, x, y, z, length = 0, 0, 40, 0, 0
	local rings = {}
	for i = 1, RingCourse.RINGS do
		heading += (r() * 2 - 1) * turn
		local px, py, pz = x, y, z
		x, z = x + math.sin(heading) * RingCourse.GAP, z + math.cos(heading) * RingCourse.GAP
		y = math.clamp(y + (r() * 2 - 1) * climb, RingCourse.BAND[1], RingCourse.BAND[2])
		length += math.sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2)
		local ring: Ring = { x = x, y = y, z = z, r = math.max(6, 15 - 0.8 * d - 0.075 * i) }
		if d >= 3 and i % 4 == 0 then -- a swaying ring every fourth, from difficulty 3
			ring.sway, ring.period = 4 + d, 3 + r() * 2
		end
		rings[i] = ring
	end
	local clean = length / RingCourse.SPEED
	return { rings = rings, stars = { clean * RingCourse.STARS[1], clean * RingCourse.STARS[2] } }
end

-- Where ring `ring` is at `t` seconds into the run (a swaying ring drifts side to side).
function RingCourse.at(ring: Ring, t: number): (number, number, number)
	local off = if ring.sway
		then ring.sway * math.sin(2 * math.pi * t / (ring.period :: number))
		else 0
	return ring.x + off, ring.y, ring.z
end

-- How the kite at (px, py, pz) passes `ring` at `t`: "perfect", "pass" or nil.
function RingCourse.through(ring: Ring, t: number, px: number, py: number, pz: number): string?
	local x, y, z = RingCourse.at(ring, t)
	local dist = math.sqrt((px - x) ^ 2 + (py - y) ^ 2 + (pz - z) ^ 2)
	return if dist <= ring.r * RingCourse.INNER
		then "perfect"
		elseif dist <= ring.r then "pass"
		else nil
end

function RingCourse.start(): Run
	return { next = 1, combo = 0, perfect = 0, left = RingCourse.START }
end

-- Ring `i` passed `how`: the clock gains time, skipped rings break the combo. Rings behind
-- `next` don't count again. Returns the new run.
function RingCourse.pass(run: Run, i: number, how: string): Run
	if i < run.next or i > RingCourse.RINGS then
		return run
	end
	local perfect = how == "perfect"
	return {
		next = i + 1,
		combo = if i > run.next then 1 else run.combo + 1,
		perfect = run.perfect + (if perfect then 1 else 0),
		left = run.left + RingCourse.BONUS + (if perfect then RingCourse.PERFECT else 0),
	}
end

-- Stars for a finished course in `time` seconds (0 when the clock ran out first).
function RingCourse.stars(course: Course, run: Run, time: number): number
	if run.next <= RingCourse.RINGS then
		return 0
	end
	return if time <= course.stars[1] then 3 elseif time <= course.stars[2] then 2 else 1
end

-- What the Ring HUD draws (G3): ring n of N, seconds left, combo, perfects.
export type Hud = { ring: number, of: number, left: number, combo: number, perfect: number }

return table.freeze(RingCourse)
