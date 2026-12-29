--!strict
-- Kite Race tracks (#1756 R1): free flight inside a tube along a closed spline instead of three
-- lanes. A track is control points (a closed Catmull-Rom loop) and a tube radius; racers fly
-- LAPS lap(s) through checkpoints in order (no skipping: the server only counts the next one).
-- A gust-boost meter fills from rings and drafting (+DRAFT speed after DRAFT_AFTER s close
-- behind a rival) and spends in BOOST bursts. Tracks unlock by race level. Pure.
local RaceTrack = {}

-- One lap (#1756): the Grand Sky Tour circles the whole map (~15,900 studs, ~2 min at the
-- ~130 studs/s cruise #1958 flies); three laps of a cross-map course ran over six minutes.
RaceTrack.LAPS = 1
RaceTrack.SPEED = 60 -- studs/s cruising
RaceTrack.BOOST = { speed = 1.5, seconds = 1.5, cost = 0.34 } -- ×speed, burst length, meter spent
RaceTrack.RING_FILL = 0.12 -- meter a boost ring adds
RaceTrack.DRAFT = 0.15 -- ×speed bonus while drafting
RaceTrack.DRAFT_AFTER = 1 -- seconds close behind before the slipstream kicks in
RaceTrack.DRAFT_REACH = 14 -- studs behind a rival (and within the tube) that count as close
RaceTrack.DRAFT_FILL = 0.08 -- meter a second of drafting adds
-- Per lap, evenly along the spline: 24 on the ~15,900-stud Grand Sky Tour is a ring every
-- ~660 studs (~5 s at 130 studs/s), ~400 on the 9,000-11,300-stud later circuits (#1756).
RaceTrack.CHECKPOINTS = 24
RaceTrack.FLOOR = 16 -- the thinnest tube radius any circuit, made or generated, may have

export type P = { x: number, y: number, z: number }
export type Track = { id: string, name: string, unlock: number, radius: number, points: { P } }

-- The course's frame: the world itself (#1756). RaceTracks points are absolute studs in
-- the live place, since a cross-map course threads the real islands and can't hang off
-- the pad (the old frame yawed and lifted a ~900-stud loop off it, #1902 R3/R6/R7).
-- RaceFly flies it, RaceCourse draws it and the server scores it through this one helper
-- so the three can never disagree. `cf` is CFrame (injected: global in game, roblox in
-- specs); `pad` stays in the signature for the callers.
function RaceTrack.origin(_pad: any, cf: any): any
	return cf.new()
end

-- The time a fair run can't exceed: the race at cruising plus half again, floored at a
-- minute (RaceRound DNFs stragglers past it; #1902 round 5 — no cap meant racing ran
-- forever). 1.5x, not 2x: doubling a two-minute cross-map lap kept a straggler flying
-- for over four minutes (#1756).
function RaceTrack.cap(track: Track): number
	return math.max(60, 1.5 * RaceTrack.LAPS * RaceTrack.length(track) / RaceTrack.SPEED)
end

-- Distance from p to the tube's centreline — the client leash's per-frame check, so
-- callers trade `steps` for speed (#1902 round 5). `steps` coarse samples find the nearest
-- stretch, then REFINE chords either side of it are measured: on #1756's cross-map lap
-- 48 coarse samples sit 160 studs apart, and the nearest sample alone read a racer dead
-- on the line as up to 80 off, past the 2x-radius leash.
RaceTrack.REFINE = 24
function RaceTrack.offSpline(track: Track, p: P, steps: number?): number
	local n = steps or RaceTrack.CHECKPOINTS * 8
	local function d2(q: P): number
		return (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 + (q.z - p.z) ^ 2
	end
	local best, at = math.huge, 0
	for i = 0, n - 1 do
		local d = d2(RaceTrack.at(track, i / n))
		if d < best then
			best, at = d, i
		end
	end
	-- Point-to-chord over the two coarse spans beside the best sample.
	local m = RaceTrack.REFINE
	local prev = RaceTrack.at(track, (at - 1) / n)
	for j = 1, 2 * m do
		local q = RaceTrack.at(track, (at - 1 + j / m) / n)
		local ex, ey, ez = q.x - prev.x, q.y - prev.y, q.z - prev.z
		local len2 = ex * ex + ey * ey + ez * ez
		local s = if len2 > 0
			then math.clamp(
				((p.x - prev.x) * ex + (p.y - prev.y) * ey + (p.z - prev.z) * ez) / len2,
				0,
				1
			)
			else 0
		best = math.min(best, d2({ x = prev.x + ex * s, y = prev.y + ey * s, z = prev.z + ez * s }))
		prev = q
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
