--!strict
-- Ballistic arcs for tag-driven world behaviours (#777): a WindLauncher flings the
-- player along a computed arc to its WindTarget, so the flight is server maths, not a
-- teleport. Points are any { X, Y, Z }: a Vector3 in game, a plain table in tests.
local Arc = {}

Arc.GRAVITY = 196.2 -- the default workspace.Gravity in studs/s^2

export type Point = { X: number, Y: number, Z: number }

-- Launch velocity that lands on `to` exactly `seconds` after leaving `from` under
-- `gravity` (the +0.5*g*t term repays the drop over the flight).
function Arc.launchVelocity(from: Point, to: Point, seconds: number, gravity: number?): Point
	local g = gravity or Arc.GRAVITY
	return {
		X = (to.X - from.X) / seconds,
		Y = (to.Y - from.Y) / seconds + 0.5 * g * seconds,
		Z = (to.Z - from.Z) / seconds,
	}
end

-- Position on the arc `elapsed` seconds after launching from `from` at `velocity`.
function Arc.position(from: Point, velocity: Point, elapsed: number, gravity: number?): Point
	local g = gravity or Arc.GRAVITY
	return {
		X = from.X + velocity.X * elapsed,
		Y = from.Y + velocity.Y * elapsed - 0.5 * g * elapsed * elapsed,
		Z = from.Z + velocity.Z * elapsed,
	}
end

-- Flight time: distance-scaled, clamped so hops stay snappy and long or high flings
-- read clearly. Climbs add a little air time.
function Arc.flightSeconds(from: Point, to: Point): number
	local flat = math.sqrt((to.X - from.X) ^ 2 + (to.Z - from.Z) ^ 2)
	local climb = math.max(to.Y - from.Y, 0)
	return math.clamp(flat / 60 + climb / 80 + 0.6, 0.8, 3)
end

-- A landing counts only inside `radius` studs of the intended target: farther out, the
-- server treats the arrival as interference (a pushed-off player), not the arc.
function Arc.lands(position: Point, target: Point, radius: number): boolean
	local dx, dy, dz = position.X - target.X, position.Y - target.Y, position.Z - target.Z
	return dx * dx + dy * dy + dz * dz <= radius * radius
end

return Arc
