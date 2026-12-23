--!strict
-- Distance and speed sanity checks. Positions are anything with X, Y, Z (Vector3 in game).

export type Point = { X: number, Y: number, Z: number }

local Movement = {}

function Movement.distance(a: Point, b: Point): number
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Is the player close enough to interact with a target (pick up, buy, open)?
function Movement.withinRange(player: Point, target: Point, range: number): boolean
	return Movement.distance(player, target) <= range
end

-- Could a character move from `from` to `to` in `seconds` at `maxSpeed` studs/s?
-- `slack` studs absorb latency and physics jitter.
function Movement.plausible(
	from: Point,
	to: Point,
	seconds: number,
	maxSpeed: number,
	slack: number
): boolean
	if seconds < 0 then
		return false
	end
	return Movement.distance(from, to) <= maxSpeed * seconds + slack
end

return Movement
