--!strict
-- Kite skydiving (#1167): the jump pad on a high island drops the player `height` studs over the
-- hub's target pad, and they dive through a trail of rings, open the kite to flare and glide in.
-- This is the flight's geometry, the same on both machines: the drop point, the ring path from
-- a per-dive seed, whether a step of the fall went through a ring, the velocity the client
-- steers at and the server's speed check. The server judges everything from its own samples of
-- the character; the client only steers and draws.
local Skydive = {}

export type V = { x: number, y: number, z: number }
export type Spec = {
	from: string, -- the zone whose island holds the jump pad
	land: V?, -- the target pad's world point (else beside the Spawn marker)
	height: number, -- the drop point, studs over the target pad
	drift: number, -- and studs off it toward the jump island
	pad: number, -- jump and target pad radius
	rings: { count: number, radius: number },
	fall: { dive: number, tuck: number, glide: number, steer: number }, -- studs/s
	flare: { perfect: { number }, good: { number } }, -- bands, studs over the pad
	limit: number, -- seconds before a dive that has not settled ends
}

-- studs a ring may stray sideways from the straight line, less near the pad; 70 (was 40, #1756)
-- spreads the longer course over more sky, scaled with the drift's growth
Skydive.WANDER = 70
Skydive.GRACE = 0.5 -- seconds after the drop before samples count (the move replicates)
Skydive.SLACK = 8 -- studs of replication jitter the speed check allows each sample
Skydive.PRACTICE_SEED = 605 -- the guided drop's near-straight ring line

local function flat(a: V, b: V): (number, number)
	local dx, dz = b.x - a.x, b.z - a.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-6 then
		return 0, 1
	end
	return dx / d, dz / d
end

-- The drop point: `height` (a site's own, else the spec's) over the target pad `land`, `drift`
-- back toward the island `from`.
function Skydive.drop(spec: Spec, land: V, from: V, height: number?): V
	local ux, uz = flat(land, from)
	local y = land.y + (height or spec.height)
	return { x = land.x + ux * spec.drift, y = y, z = land.z + uz * spec.drift }
end

-- Ring `i`'s centre: the rings step evenly down from the drop to the top of the good flare band,
-- easing across toward the pad, and wander sideways from `seed` (the same on every machine).
function Skydive.ring(spec: Spec, drop: V, land: V, i: number, seed: number): V
	local f = i / (spec.rings.count + 1)
	local ease = f * f * (3 - 2 * f)
	local top = land.y + spec.flare.good[2]
	local ux, uz = flat(drop, land)
	local wander = ((seed * 7919 + i * 104729) % 997) / 498 - 1
	local side = wander * Skydive.WANDER * (1 - f)
	return {
		x = drop.x + (land.x - drop.x) * ease - uz * side,
		y = drop.y + (top - drop.y) * f,
		z = drop.z + (land.z - drop.z) * ease + ux * side,
	}
end

function Skydive.path(spec: Spec, drop: V, land: V, seed: number): { V }
	local rings = {}
	for i = 1, spec.rings.count do
		rings[i] = Skydive.ring(spec, drop, land, i, seed)
	end
	return rings
end

-- Whether the fall from `a` to `b` went down through `ring`, a level hoop of `radius` studs:
-- where the step crosses the ring's height, it is inside the hoop. Any sample rate works.
function Skydive.crosses(a: V, b: V, ring: V, radius: number): boolean
	if a.y < ring.y or b.y > ring.y or a.y == b.y then
		return false
	end
	local t = (a.y - ring.y) / (a.y - b.y)
	local x, z = a.x + (b.x - a.x) * t - ring.x, a.z + (b.z - a.z) * t - ring.z
	return x * x + z * z <= radius * radius
end

-- The velocity the client steers at, from the camera's unit `look`. Diving, looking down speeds
-- the fall from `dive` to `tuck` and the level part of the look carries you up to `steer`
-- sideways; under the open kite the fall slows to `glide` and the kite carries you forward.
function Skydive.velocity(spec: Spec, open: boolean, look: V): V
	local fall = spec.fall
	local level = math.sqrt(look.x * look.x + look.z * look.z)
	local hx, hz = 0, 0
	if level > 1e-3 then
		hx, hz = look.x / level, look.z / level
	end
	if open then
		return { x = hx * fall.steer, y = -fall.glide, z = hz * fall.steer }
	end
	local down, side = math.clamp(-look.y, 0, 1), math.min(level, 1) * fall.steer
	return { x = hx * side, y = -(fall.dive + (fall.tuck - fall.dive) * down), z = hz * side }
end

-- The fastest a fair dive moves, studs/s.
function Skydive.top(spec: Spec): number
	return math.sqrt(spec.fall.tuck ^ 2 + spec.fall.steer ^ 2)
end

-- Whether a move from `a` to `b` in `dt` seconds is one a fair dive can make.
function Skydive.plausible(spec: Spec, a: V, b: V, dt: number): boolean
	local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
	return math.sqrt(dx * dx + dy * dy + dz * dz) <= Skydive.top(spec) * dt * 1.5 + Skydive.SLACK
end

return Skydive
