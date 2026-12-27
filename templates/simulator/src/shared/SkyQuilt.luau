--!strict
-- SkyQuilt (#1311): the Patchwork Sky's stitched war-world. While the event runs every island
-- is pulled in round the hub and sewn into one landmass: the patches sit on a ring in zone order
-- (the tightest ring their footprints fit on, never overlapping), each a seeded step up or down
-- from the hub's level, so one torn gap of at least GAP studs runs between any two neighbours.
-- Pure and seeded from the event (Lune specs); Patchwork moves the parts and undoes it all.
local SkyQuilt = {}

SkyQuilt.GAP = 48 -- studs of torn sky between neighbouring patches, at their closest
SkyQuilt.LIFT = 3 -- studs at most: each patch's seeded step up or down from the hub's level

export type Point = { x: number, y: number, z: number }
-- A patch of the quilt: its middle, the circle round its footprint, and the level players
-- walk at (the top of its landing pad, which may differ from the middle's height).
export type Patch = { name: string, centre: Point, radius: number, level: number }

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
-- its radius out, so all of them are GAP or more off the hub; `base` is as small as fits.
function SkyQuilt.ring(seed: string, hub: Patch, patches: { Patch }): { Point }
	local n = #patches
	if n == 0 then
		return {}
	end
	local function round(base: number): number -- the angle the closed ring needs at `base`
		if n == 1 then
			return 0
		end
		local sum = 0
		for i, a in patches do
			local b = patches[i % n + 1]
			sum += apart(base + a.radius, a.radius, base + b.radius, b.radius)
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
	local c, first = hub.centre, patches[1].centre
	local angle = math.atan2(first.z - c.z, first.x - c.x)
	local placed = {}
	for i, patch in patches do
		local out = base + patch.radius
		local lift = (SkyQuilt.unit(seed, patch.name .. "/lift") * 2 - 1) * SkyQuilt.LIFT
		local y = patch.centre.y + (hub.level + lift - patch.level) -- its level onto the hub's
		placed[i] = { x = c.x + math.cos(angle) * out, y = y, z = c.z + math.sin(angle) * out }
		local b = patches[i % n + 1]
		angle += slack + (if n > 1 then apart(out, patch.radius, base + b.radius, b.radius) else 0)
	end
	return placed
end

return SkyQuilt
