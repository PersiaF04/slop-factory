--!strict
-- The Starfall Bowl's updrafts (#1807): inside a StarfallVent column the root rises toward
-- RISE studs/s; above the floor and out of a column it glides, falling no faster than GLIDE,
-- so a player lifted off a vent can drift to a gold star (caught 6+ studs up). Pure: `velocity`
-- takes the root's bowl-space position and vertical speed; StarfallMount applies it.
local StarfallLift = {}

StarfallLift.RISE = 28 -- studs/s up a vent
StarfallLift.EASE = 0.25 -- share of the gap to RISE closed each frame
StarfallLift.GLIDE = -7 -- the slowest a glider falls, studs/s
StarfallLift.FLOOR = 1.5 -- studs over the floor below which the glide lets go (landing)

-- `vents` lists { x, z, radius, top } in bowl space; `p` is { x, y, z }; `vy` the speed up.
function StarfallLift.velocity(vents: { { number } }, p: { number }, vy: number): number
	for _, v in vents do
		local dx, dz = p[1] - v[1], p[3] - v[2]
		if dx * dx + dz * dz <= v[3] * v[3] and p[2] < v[4] then
			return vy + (StarfallLift.RISE - vy) * StarfallLift.EASE
		end
	end
	if p[2] > StarfallLift.FLOOR + 3 and vy < StarfallLift.GLIDE then
		return StarfallLift.GLIDE
	end
	return vy
end

return table.freeze(StarfallLift)
