--!strict
-- Kite Race tracks (#1756 R1): free flight inside a tube along a closed spline instead of three
-- lanes. A track is control points (a closed Catmull-Rom loop) and a tube radius; racers fly
-- LAPS laps through checkpoints in order (no skipping: the server only counts the next one).
-- A gust-boost meter fills from rings and drafting (+DRAFT speed after DRAFT_AFTER s close
-- behind a rival) and spends in BOOST bursts. Tracks unlock by race level. Pure.
local RaceTrack = {}

RaceTrack.LAPS = 3
RaceTrack.SPEED = 60 -- studs/s cruising
RaceTrack.BOOST = { speed = 1.5, seconds = 1.5, cost = 0.34 } -- ×speed, burst length, meter spent
RaceTrack.RING_FILL = 0.12 -- meter a boost ring adds
RaceTrack.DRAFT = 0.15 -- ×speed bonus while drafting
RaceTrack.DRAFT_AFTER = 1 -- seconds close behind before the slipstream kicks in
RaceTrack.DRAFT_REACH = 14 -- studs behind a rival (and within the tube) that count as close
RaceTrack.DRAFT_FILL = 0.08 -- meter a second of drafting adds
RaceTrack.CHECKPOINTS = 12 -- per lap, evenly along the spline

export type P = { x: number, y: number, z: number }
export type Track = { id: string, name: string, unlock: number, radius: number, points: { P } }

-- The course's world frame off the pad: yawed 180° so the loop runs away from the plaza
-- (its east-edge obby stairs clipped leg 1, #1902 R3), then 140 studs out so the loop
-- clears NextIsland, which sat inside the course volume (#1902 R6). RaceFly flies it,
-- RaceCourse draws it and the server scores it — one helper so the three can never
-- disagree. `cf` is CFrame (injected: global in game, roblox in specs).
function RaceTrack.origin(pad: any, cf: any): any
	-- 140 out, 200 up into open sky — at 60 the tube clipped the hub decor (#1902 R7).
	return pad.CFrame * cf.Angles(0, math.pi, 0) * cf.new(140, 200, 0)
end

-- The time a fair run can't exceed: three laps at cruising doubled, floored at a minute
-- (RaceRound DNFs stragglers past it; #1902 round 5 — no cap meant racing ran forever).
function RaceTrack.cap(track: Track): number
	return math.max(60, 2 * RaceTrack.LAPS * RaceTrack.length(track) / RaceTrack.SPEED)
end

-- Distance from p to the tube's centreline, sampled along the closed spline — the client
-- leash's per-frame check, so callers can trade steps for speed (#1902 round 5).
function RaceTrack.offSpline(track: Track, p: P, steps: number?): number
	local n = steps or RaceTrack.CHECKPOINTS * 8
	local best = math.huge
	for i = 0, n - 1 do
		local q = RaceTrack.at(track, i / n)
		local d = (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 + (q.z - p.z) ^ 2
		if d < best then
			best = d
		end
	end
	return math.sqrt(best)
end

-- The tracks a race level has opened, from a track list (shared/RaceTracks holds the six).
function RaceTrack.unlocked(tracks: { Track }, level: number): { string }
	local out = {}
	for _, t in tracks do
		if level >= t.unlock then
			table.insert(out, t.id)
		end
	end
	return out
end

-- A lap's length in studs, summed over `steps` samples of the spline.
function RaceTrack.length(track: Track, steps: number?): number
	local n, total = steps or 120, 0
	local prev = RaceTrack.at(track, 0)
	for i = 1, n do
		local q = RaceTrack.at(track, i / n)
		total += math.sqrt((q.x - prev.x) ^ 2 + (q.y - prev.y) ^ 2 + (q.z - prev.z) ^ 2)
		prev = q
	end
	return total
end

-- The spline parameter `u` nearest `p`, sampled like offSpline — the steering assist
-- anchors its lookahead there so a drifting racer re-centres, not just follows (#1902 R8).
function RaceTrack.along(track: Track, p: P, steps: number?): number
	local n, best, u = steps or RaceTrack.CHECKPOINTS * 8, math.huge, 0
	for i = 0, n - 1 do
		local q = RaceTrack.at(track, i / n)
		local d = (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 + (q.z - p.z) ^ 2
		if d < best then
			best, u = d, i / n
		end
	end
	return u
end

-- The point `u` (0..1, wrapping) of the way round the closed loop (Catmull-Rom).
function RaceTrack.at(track: Track, u: number): P
	local pts, n = track.points, #track.points
	local f = (u % 1) * n
	local i = math.floor(f)
	local s = f - i
	local a, b, c, d =
		pts[(i - 1) % n + 1], pts[i % n + 1], pts[(i + 1) % n + 1], pts[(i + 2) % n + 1]
	local function cr(k: string): number
		local p0, p1, p2, p3 = (a :: any)[k], (b :: any)[k], (c :: any)[k], (d :: any)[k]
		return 0.5
			* (
				(2 * p1)
				+ (-p0 + p2) * s
				+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * s * s
				+ (-p0 + 3 * p1 - 3 * p2 + p3) * s * s * s
			)
	end
	return { x = cr("x"), y = cr("y"), z = cr("z") }
end

-- Checkpoint `k` (1..CHECKPOINTS) of a lap.
function RaceTrack.checkpoint(track: Track, k: number): P
	return RaceTrack.at(track, (k - 1) / RaceTrack.CHECKPOINTS)
end

-- A racer's progress: { lap, next } (the next checkpoint). Passing checkpoint `k` counts only
-- when it's the next one and the racer is inside the tube there. Returns whether it counted.
export type Progress = { lap: number, next: number }

function RaceTrack.pass(track: Track, run: Progress, k: number, at: P): boolean
	local c = RaceTrack.checkpoint(track, k)
	local d2 = (at.x - c.x) ^ 2 + (at.y - c.y) ^ 2 + (at.z - c.z) ^ 2
	if k ~= run.next or d2 > track.radius ^ 2 then
		return false
	end
	run.next = k % RaceTrack.CHECKPOINTS + 1
	if run.next == 1 then
		run.lap += 1
	end
	return true
end

function RaceTrack.finished(run: Progress): boolean
	return run.lap > RaceTrack.LAPS
end

-- Heading maths and the shared clocks for the fly assist, the leash and the
-- server's plausibility cap on a client-simulated path (#1902 R8).
function RaceTrack.steer(dir: P, goal: P, max: number): P
	local function unit(v: P): P
		local l = math.sqrt(v.x ^ 2 + v.y ^ 2 + v.z ^ 2)
		return if l < 1e-9
			then { x = 0, y = 0, z = -1 }
			else { x = v.x / l, y = v.y / l, z = v.z / l }
	end
	local d, g = unit(dir), unit(goal)
	local cos = math.clamp(d.x * g.x + d.y * g.y + d.z * g.z, -1, 1)
	if math.acos(cos) <= max then
		return g
	end
	-- Rotate `max` radians in the dir-goal plane (any perpendicular when antipodal).
	local perp = { x = g.x - d.x * cos, y = g.y - d.y * cos, z = g.z - d.z * cos }
	local pl = math.sqrt(perp.x ^ 2 + perp.y ^ 2 + perp.z ^ 2)
	if pl < 1e-6 then
		local a = if math.abs(d.x) < 0.9 then { x = 1, y = 0, z = 0 } else { x = 0, y = 1, z = 0 }
		perp = { x = d.y * a.z - d.z * a.y, y = d.z * a.x - d.x * a.z, z = d.x * a.y - d.y * a.x }
		pl = math.sqrt(perp.x ^ 2 + perp.y ^ 2 + perp.z ^ 2)
	end
	local sn, cs = math.sin(max), math.cos(max)
	return {
		x = d.x * cs + perp.x / pl * sn,
		y = d.y * cs + perp.y / pl * sn,
		z = d.z * cs + perp.z / pl * sn,
	}
end

-- `offFor` seconds spent more than two radii off the centreline snaps back to the last
-- checkpoint (#1902 R5's leash): returns (snap now, the timer to keep).
function RaceTrack.leash(track: Track, off: number, offFor: number, dt: number): (boolean, number)
	if off <= track.radius * 2 then
		return false, 0
	end
	offFor += dt
	return offFor > 1.5, offFor
end

-- `at` pulled back to `maxD` studs from `last` (nil `last` accepts the report whole):
-- the reported path can never outrun maxD studs a tick, whatever the client sends.
function RaceTrack.bound(last: P?, at: P, maxD: number): P
	local l = last :: P -- nil-checked below; a cast keeps strict narrowable
	if l == nil then
		return at
	end
	local dx, dy, dz = at.x - l.x, at.y - l.y, at.z - l.z
	local t = math.min(1, maxD / math.sqrt(dx * dx + dy * dy + dz * dz))
	return { x = l.x + dx * t, y = l.y + dy * t, z = l.z + dz * t }
end

-- Race order: more laps, then a later checkpoint, then whoever got there first.
function RaceTrack.ahead(a: Progress, b: Progress): boolean
	if a.lap ~= b.lap then
		return a.lap > b.lap
	end
	return a.next > b.next -- `next` is checkpoints passed this lap + 1 (the lap ticks at the line)
end

-- The meter after `dt` seconds of drafting, or a ring; and a boost's spend.
function RaceTrack.fill(meter: number, rings: number, draftSeconds: number): number
	return math.min(1, meter + rings * RaceTrack.RING_FILL + draftSeconds * RaceTrack.DRAFT_FILL)
end

function RaceTrack.boost(meter: number): (boolean, number)
	if meter < RaceTrack.BOOST.cost then
		return false, meter
	end
	return true, meter - RaceTrack.BOOST.cost
end

-- Speed multiplier for a racer boosting and/or drafting for `drafted` seconds.
function RaceTrack.speed(boosting: boolean, drafted: number): number
	local m = if boosting then RaceTrack.BOOST.speed else 1
	return m * (if drafted >= RaceTrack.DRAFT_AFTER then 1 + RaceTrack.DRAFT else 1)
end

return table.freeze(RaceTrack)
