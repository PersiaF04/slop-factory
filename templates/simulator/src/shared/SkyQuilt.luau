--!strict
-- SkyQuilt (#1311): the Patchwork Sky's stitched war-world. While the event runs every island
-- is pulled in round the hub and sewn into one landmass: the patches sit on a ring in zone order
-- (the tightest ring their footprints fit on, never overlapping), each a seeded step up or down
-- from the hub's level, so one torn gap of at least GAP studs runs between any two neighbours.
-- Pure and seeded from the event (Lune specs); Patchwork moves the parts and undoes it all.
local SkyQuilt = {}

SkyQuilt.GAP = 48 -- studs of torn sky between neighbouring patches, at their closest
SkyQuilt.LIFT = 3 -- studs at most: each patch's seeded step up or down from the hub's level
SkyQuilt.STEP = 4 -- studs between the samples that feel for a patch's rim
SkyQuilt.FLOOR = 16 -- studs: a rim this near the patch's level takes a bridge; higher is a cliff
SkyQuilt.LANES = { 0, -40, 40, -80, 80 } -- studs aside: the lines a bridge tries, in order
SkyQuilt.SLOPE = 30 -- degrees: the steepest bridge laid; a pair that needs more gets none

export type Point = { x: number, y: number, z: number }
-- A patch of the quilt: its middle, the circle round its footprint, and the level players
-- walk at (the top of its landing pad, which may differ from the middle's height). `ground`
-- feels its walkable top at a point on the level, where it stands now (nil: open sky there).
export type Patch = {
	name: string,
	centre: Point,
	radius: number,
	level: number,
	ground: ((x: number, z: number) -> number?)?,
	fixed: boolean?,
}
export type Bridge = { a: string, b: string, from: Point, to: Point }

-- A deterministic number in [0, 1) for a seed and a key (xorshift over the bytes).
function SkyQuilt.unit(seed: string, key: string): number
	local h, text = 2463534242, seed .. "/" .. key
	for i = 1, #text + 8 do -- 8 more rounds, so the last bytes reach every bit
		h = bit32.bxor(h, string.byte(text, i) or 0)
		h = bit32.bxor(h, bit32.lshift(h, 13))
		h = bit32.bxor(h, bit32.rshift(h, 17))
		h = bit32.bxor(h, bit32.lshift(h, 5))
	end
	return h / 4294967296
end

-- The least angle round the hub that keeps two patches, at `da` and `db` studs out, GAP apart.
local function apart(da: number, ra: number, db: number, rb: number): number
	local s = ra + rb + SkyQuilt.GAP
	return math.acos(math.clamp((da * da + db * db - s * s) / (2 * da * db), -1, 1))
end

-- Where each patch's middle goes: `patches` round `hub`, in order, starting on the first one's
-- own bearing from the hub so the world keeps its rough geography. Each patch sits `base` +
-- its radius out, so all of them are GAP or more off the hub; `base` is as small as fits. A
-- `fixed` first patch (the template's plaza) holds its own place, and the ring closes round it.
function SkyQuilt.ring(seed: string, hub: Patch, patches: { Patch }): { Point }
	local n = #patches
	if n == 0 then
		return {}
	end
	local c = hub.centre
	local function out(patch: Patch, base: number): number -- studs from the hub's middle
		local at = patch.centre
		return if patch.fixed
			then math.sqrt((at.x - c.x) ^ 2 + (at.z - c.z) ^ 2)
			else base + patch.radius
	end
	local function round(base: number): number -- the angle the closed ring needs at `base`
		if n == 1 then
			return 0
		end
		local sum = 0
		for i, a in patches do
			local b = patches[i % n + 1]
			sum += apart(out(a, base), a.radius, out(b, base), b.radius)
		end
		return sum
	end
	local lo = hub.radius + SkyQuilt.GAP
	local base = lo
	if round(lo) > 2 * math.pi then
		local hi = lo * 2
		while round(hi) > 2 * math.pi do
			hi *= 2
		end
		for _ = 1, 40 do -- the tightest base that still closes the ring
			local mid = (lo + hi) / 2
			if round(mid) > 2 * math.pi then
				lo = mid
			else
				hi = mid
			end
		end
		base = hi
	end
	local slack = (2 * math.pi - round(base)) / n -- any room left, shared out evenly
	local first = patches[1].centre
	local angle = math.atan2(first.z - c.z, first.x - c.x)
	local placed = {}
	for i, patch in patches do
		local d, b = out(patch, base), patches[i % n + 1]
		local lift = (SkyQuilt.unit(seed, patch.name .. "/lift") * 2 - 1) * SkyQuilt.LIFT
		local y = patch.centre.y + (hub.level + lift - patch.level) -- its level onto the hub's
		placed[i] = if patch.fixed
			then table.clone(patch.centre)
			else { x = c.x + math.cos(angle) * d, y = y, z = c.z + math.sin(angle) * d }
		angle += slack + (if n > 1 then apart(d, patch.radius, out(b, base), b.radius) else 0)
	end
	return placed
end

-- Where a patch's ground ends along a line: walking in from its footprint's circle along the
-- level unit `dir` (through `from`, a point on the level), the first sample with ground under
-- it. Returns how far out that is and the ground's top; nil if there is none, or it is a cliff.
function SkyQuilt.rim(
	patch: Patch,
	from: { x: number, z: number },
	dir: { x: number, z: number }
): (number?, number?)
	local t = patch.radius
	while t >= 0 and patch.ground do
		local top = patch.ground(from.x + dir.x * t, from.z + dir.z * t)
		if top then
			return if math.abs(top - patch.level) <= SkyQuilt.FLOOR then t else nil, top
		end
		t -= SkyQuilt.STEP
	end
	return nil
end

-- A patch's shore, felt with its ground probe round 32 bearings from the middle: its level
-- (the median height its ground ends at, so a few cliffs or props don't move it) and its radius
-- (the farthest its ground reaches, with 4 STEPs to spare). Nil if the probe finds no ground.
function SkyQuilt.shore(patch: Patch): (number?, number?)
	local tops, far, c = {}, nil :: number?, patch.centre
	for k = 0, 31 do
		local dir = { x = math.cos(k * math.pi / 16), z = math.sin(k * math.pi / 16) }
		local t = patch.radius
		while t >= 0 and patch.ground do
			local top = patch.ground(c.x + dir.x * t, c.z + dir.z * t)
			if top then
				far = math.max(far or 0, t)
				table.insert(tops, top)
				break
			end
			t -= SkyQuilt.STEP
		end
	end
	if not far then
		return nil
	end
	table.sort(tops)
	return tops[math.ceil(#tops / 2)], (far :: number) + SkyQuilt.STEP * 4
end

-- The quilt's bridges once `patches` sit at `placed` (ring) round `hub` (which stays put): one
-- between each pair of ring neighbours and one from the hub out to each patch, straight from
-- rim to rim along the line between their middles or the first of LANES beside it that both
-- ends' ground reaches, no steeper than SLOPE and never cutting across the hub.
function SkyQuilt.bridges(hub: Patch, patches: { Patch }, placed: { Point }): { Bridge }
	local bridges, most, h = {}, math.tan(math.rad(SkyQuilt.SLOPE)), hub.centre
	local function lane(a: Patch, at: Point, b: Patch, bt: Point, u: any, side: number): Bridge?
		local sx, sz = -u.z * side, u.x * side -- aside, on the level
		local ra, ya = SkyQuilt.rim(a, { x = a.centre.x + sx, z = a.centre.z + sz }, u)
		local rb, yb = SkyQuilt.rim(
			b,
			{ x = b.centre.x + sx, z = b.centre.z + sz },
			{ x = -u.x, z = -u.z }
		)
		if not ra or not rb or not ya or not yb then
			return nil
		end
		local ta, tb, ha, hb = ra :: number, rb :: number, ya :: number, yb :: number
		local run = math.sqrt((bt.x - at.x) ^ 2 + (bt.z - at.z) ^ 2) - ta - tb
		local from =
			{ x = at.x + sx + u.x * ta, y = ha + at.y - a.centre.y, z = at.z + sz + u.z * ta }
		local to =
			{ x = bt.x + sx - u.x * tb, y = hb + bt.y - b.centre.y, z = bt.z + sz - u.z * tb }
		-- the point of the span nearest the hub's middle: a ring bridge never crosses the hub
		local f =
			math.clamp(((h.x - from.x) * u.x + (h.z - from.z) * u.z) / math.max(run, 1e-6), 0, 1)
		local near =
			math.sqrt((from.x + u.x * run * f - h.x) ^ 2 + (from.z + u.z * run * f - h.z) ^ 2)
		if
			(a == hub or near > hub.radius)
			and run > 0
			and math.abs(to.y - from.y) <= run * most
		then
			return { a = a.name, b = b.name, from = from, to = to }
		end
		return nil
	end
	local function span(a: Patch, at: Point, b: Patch, bt: Point)
		local dx, dz = bt.x - at.x, bt.z - at.z
		local d = math.sqrt(dx * dx + dz * dz)
		for _, side in SkyQuilt.LANES do
			local bridge = lane(a, at, b, bt, { x = dx / d, z = dz / d }, side)
			if bridge then
				table.insert(bridges, bridge)
				return
			end
		end
	end
	local n = #patches
	for i, patch in patches do
		span(hub, hub.centre, patch, placed[i])
		if n > 2 or (n == 2 and i == 1) then
			span(patch, placed[i], patches[i % n + 1], placed[i % n + 1])
		end
	end
	return bridges
end

return SkyQuilt
