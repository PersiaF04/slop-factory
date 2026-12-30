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
RaceTrack.SPEED = 130 -- studs/s cruising on the Grand Tour / generated laps (#1902 R12)
RaceTrack.SPEED_DEFAULT = 60 -- hand-made small circuits: ~0.6 s between rings at
-- 130 is unsteerable at a 2 rad/s cap (the ~5 s hands-off loop, #1902 R13)
RaceTrack.BOOST = { speed = 1.55, seconds = 1.5, cost = 0.34 } -- ×speed (~200 studs/s), burst, meter spent
RaceTrack.RING_FILL = 0.12 -- meter a boost ring adds
RaceTrack.DRAFT = 0.15 -- ×speed bonus while drafting
RaceTrack.DRAFT_AFTER = 1 -- seconds close behind before the slipstream kicks in
RaceTrack.DRAFT_REACH = 14 -- studs behind a rival (and within the tube) that count as close
RaceTrack.DRAFT_FILL = 0.08 -- meter a second of drafting adds
-- Per lap, evenly along the spline: 24 on the ~15,900-stud Grand Sky Tour is a ring every
-- ~660 studs (~5 s at 130 studs/s), ~400 on the 9,000-11,300-stud later circuits (#1756).
RaceTrack.CHECKPOINTS = 24
RaceTrack.FLOOR = 16 -- the thinnest tube radius any circuit, made or generated, may have
-- Rings read big on a hang glider (#1902 R12): the drawn ring radius is the
-- capture radius — one source so RaceCourse, the client pass flags and the
-- server's `pass` can never disagree about how wide a gate is.
RaceTrack.RING_SCALE = 2.5 -- gate radius = track.radius × RING_SCALE

export type P = { x: number, y: number, z: number }
export type Track = {
	id: string,
	name: string,
	unlock: number,
	radius: number,
	points: { P },
	speed: number?,
}

-- One source for a circuit's cruise (#1902 R13): vast generated tracks set
-- `speed` (their rings sit far apart); the small hand-made ones fall back.
function RaceTrack.speedOf(track: Track): number
	return track.speed or RaceTrack.SPEED_DEFAULT
end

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
	return math.max(60, 1.5 * RaceTrack.LAPS * RaceTrack.length(track) / RaceTrack.speedOf(track))
end

-- Distance from p to the tube's centreline — the stray respawn's per-frame check, so
-- callers trade `steps` for speed (#1902 round 5). `steps` coarse samples find the nearest
-- stretch, then REFINE chords either side of it are measured: on #1756's cross-map lap
-- 48 coarse samples sit 160 studs apart, and the nearest sample alone read a racer dead
-- on the line as up to 80 off, past the 6x-radius stray bound.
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
-- when it's the next one and the racer is inside the ring's reach there — rings sit off
-- the centreline, so the rail's steering is what lines a pass up (#1902 R9).
export type Progress = { lap: number, next: number }

function RaceTrack.pass(track: Track, run: Progress, k: number, at: P): boolean
	local c = RaceTrack.ring(track, k)
	local d2 = (at.x - c.x) ^ 2 + (at.y - c.y) ^ 2 + (at.z - c.z) ^ 2
	if k ~= run.next or d2 > (track.radius * RaceTrack.RING_SCALE) ^ 2 then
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

-- `at` pulled back to `maxD` studs from `last` (nil `last` accepts the report whole):
-- the server's plausibility cap on a client-simulated path — the reported path can
-- never outrun maxD studs a tick, whatever the client sends (#1902 R8).
function RaceTrack.bound(last: P?, at: P, maxD: number): P
	local l = last :: P -- nil-checked below; a cast keeps strict narrowable
	if l == nil then
		return at
	end
	local dx, dy, dz = at.x - l.x, at.y - l.y, at.z - l.z
	local t = math.min(1, maxD / math.sqrt(dx * dx + dy * dy + dz * dz))
	return { x = l.x + dx * t, y = l.y + dy * t, z = l.z + dz * t }
end

export type Frame = { at: P, tan: P, right: P, up: P }

-- The rail's pure maths (#1902 R9): `frame` gives the tube's tangent and the right/up
-- of its cross-section at `u`; `advance` steps `u` at `speed` studs/s on a `len` loop;
-- `clampOff` walls a cross-section offset at `maxR`; `ring` puts checkpoint k's gate
-- off the centreline by a deterministic spread, so steering lines passes up.

function RaceTrack.frame(track: Track, u: number): Frame
	local a, b = RaceTrack.at(track, u - 1e-3), RaceTrack.at(track, u + 1e-3)
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	local l = math.sqrt(dx * dx + dy * dy + dz * dz)
	local tan = if l < 1e-9
		then { x = 0, y = 0, z = -1 }
		else { x = dx / l, y = dy / l, z = dz / l }
	-- right = forward x world-up; a near-vertical tangent falls back to world X.
	local rx, _, rz = -tan.z, 0, tan.x
	local rl = math.sqrt(rx * rx + rz * rz)
	if rl < 1e-6 then
		rx, rz, rl = 1, 0, 1
	end
	local right = { x = rx / rl, y = 0, z = rz / rl }
	-- up = right x forward
	local up = {
		x = right.y * tan.z - right.z * tan.y,
		y = right.z * tan.x - right.x * tan.z,
		z = right.x * tan.y - right.y * tan.x,
	}
	return { at = RaceTrack.at(track, u), tan = tan, right = right, up = up }
end

-- Turn `dir` at most `max` radians toward `goal` in their shared plane — the idle
-- nudge toward the next ring (#1902 R9): it only runs while there's no input.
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

-- The free-flight rules (#1902 R9/R12): `stray` is "far off" — more than 6 radii
-- off the tube OR more than 250 studs (or one ring gap, on a cross-map lap whose
-- rings sit ~640 apart, #1756) from the next ring; held by `returnIn` for 3 s it
-- respawns at the seat before the next gate (the countdown is 3 - for_).
-- `wrongWay` is heading more than 110° off the next ring, held for 2 s client-
-- side; `missed` needs BOTH past ring `k`'s plane and outside its capture disc.
local reaches: { [Track]: number } = setmetatable({}, { __mode = "k" }) :: any -- per-frame
function RaceTrack.stray(track: Track, p: P, ring: P): boolean
	local d2 = (p.x - ring.x) ^ 2 + (p.y - ring.y) ^ 2 + (p.z - ring.z) ^ 2
	local reach = reaches[track]
	if not reach then
		reach = math.max(250, RaceTrack.length(track) / RaceTrack.CHECKPOINTS)
		reaches[track] = reach
	end
	return RaceTrack.offSpline(track, p) > track.radius * 6 or d2 > reach * reach
end

-- Held-true timer (`secs` default 3 — the stray respawn; #1902 R12 reuses it
-- at 2 s for the forgiving wrong-way flag).
function RaceTrack.returnIn(
	far: boolean,
	for_: number,
	dt: number,
	secs: number?
): (boolean, number)
	local hold = secs or 3
	if not far then
		return false, 0
	end
	for_ += dt
	return for_ > hold, for_
end

-- More than 110° off the bearing to the next ring (#1902 R12 — a quick glance
-- aside or a wide banked turn must not flag; the caller holds it for 2 s).
function RaceTrack.wrongWay(d: P, toRing: P): boolean
	local l = math.sqrt(toRing.x ^ 2 + toRing.y ^ 2 + toRing.z ^ 2)
	if l < 1e-6 then
		return false
	end
	return (d.x * toRing.x + d.y * toRing.y + d.z * toRing.z) / l < math.cos(math.rad(110))
end

-- Down-course of ring `k`'s gate plane AND outside its (scaled) capture disc:
-- flying through the gate wide isn't a miss until you're both past and away
-- (#1902 R12 — a clipped ring edge still counts the pass instead).
function RaceTrack.missed(track: Track, k: number, p: P): boolean
	local c, f = RaceTrack.ring(track, k), RaceTrack.frame(track, (k - 1) / RaceTrack.CHECKPOINTS)
	local past = (p.x - c.x) * f.tan.x + (p.y - c.y) * f.tan.y + (p.z - c.z) * f.tan.z
	local d2 = (p.x - c.x) ^ 2 + (p.y - c.y) ^ 2 + (p.z - c.z) ^ 2
	return past > 0 and d2 > (track.radius * RaceTrack.RING_SCALE) ^ 2
end

-- Screen-offset steering (#1902 R12): a dead zone around centre, then the turn
-- rate grows with the offset to `cap` rad/s — the mouse steers by how far it
-- sits from screen centre, and a stick/keys feed the same curve.
RaceTrack.TURN_DZ = 0.12
function RaceTrack.mouseTurn(off: number, cap: number): number
	local a = math.abs(off)
	if a <= RaceTrack.TURN_DZ then
		return 0
	end
	return math.sign(off) * cap * math.min(1, (a - RaceTrack.TURN_DZ) / (1 - RaceTrack.TURN_DZ))
end

-- The mouse's virtual stick springs home at `rate` studs of magnitude per
-- second (#1902 R13): zero input means a zero stick, so a hands-off racer
-- never holds a turn — the old GetMouseLocation offset read (-1,-1) outside
-- the window and circled forever.
function RaceTrack.stickDecay(x: number, y: number, rate: number, dt: number): (number, number)
	local m = math.sqrt(x * x + y * y)
	if m <= rate * dt then
		return 0, 0
	end
	local k = (m - rate * dt) / m
	return x * k, y * k
end

-- The GO / stray-respawn seat (#1902 R11): ~SEAT_BACK studs BEFORE the required
-- ring along the closed spline — never on or past its gate plane, so a hands-off
-- racer flies through it and the server counts the pass. Seating ON the gate was
-- the live ~6 s respawn loop: at the plane facing an offset centre sent the kite
-- sideways off the tube, and ring 1's pass never scored.
RaceTrack.SEAT_BACK = 70 -- studs before the gate
function RaceTrack.seat(track: Track, k: number): P
	local back = RaceTrack.SEAT_BACK / RaceTrack.length(track)
	return RaceTrack.at(track, (k - 1) / RaceTrack.CHECKPOINTS - back)
end

-- The chase camera's look target (#1902 R11): 40 studs along the heading, the
-- direction blended at most 15% toward the next ring — and only while the ring
-- stays within ~±35 degrees of the heading, so a turn never drags the kite
-- off-frame (`d` is the unit heading).
function RaceTrack.chaseLook(at: P, d: P, ring: P): P
	local ux, uy, uz = d.x, d.y, d.z
	local rx, ry, rz = ring.x - at.x, ring.y - at.y, ring.z - at.z
	local l = math.sqrt(rx * rx + ry * ry + rz * rz)
	if l >= 1e-6 and (d.x * rx + d.y * ry + d.z * rz) / l >= 0.819 then -- cos(35 deg)
		local wx, wy, wz =
			ux * 0.85 + rx / l * 0.15, uy * 0.85 + ry / l * 0.15, uz * 0.85 + rz / l * 0.15
		local wl = math.sqrt(wx * wx + wy * wy + wz * wz)
		ux, uy, uz = wx / wl, wy / wl, wz / wl
	end
	return { x = at.x + ux * 40, y = at.y + uy * 40, z = at.z + uz * 40 }
end

-- The intro flyover (#1902 R9): `n` shots `lift` studs above the spline, each
-- looking down-course — the camera's sweep of the course before GO.
function RaceTrack.flyover(track: Track, n: number, lift: number): { { eye: P, look: P } }
	local shots = {}
	for i = 0, n - 1 do
		local u = i / n
		local a, b = RaceTrack.frame(track, u), RaceTrack.at(track, u + 1.5 / n)
		shots[i + 1] = {
			eye = { x = a.at.x, y = a.at.y + lift, z = a.at.z },
			look = { x = b.x, y = b.y, z = b.z },
		}
	end
	return shots
end
function RaceTrack.ring(track: Track, k: number): P
	local f = RaceTrack.frame(track, (k - 1) / RaceTrack.CHECKPOINTS)
	-- ~0.6x of the SCALED gate radius at the widest (#1902 R12) — a gate still
	-- asks for real steering but never sits near the tube wall.
	local r = track.radius * RaceTrack.RING_SCALE
	local ox = 0.5 * r * math.sin(k * 2.4)
	local oy = 0.4 * r * math.cos(k * 1.7)
	return {
		x = f.at.x + f.right.x * ox + f.up.x * oy,
		y = f.at.y + f.right.y * ox + f.up.y * oy,
		z = f.at.z + f.right.z * ox + f.up.z * oy,
	}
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
