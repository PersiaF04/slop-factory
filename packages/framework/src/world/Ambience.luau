--!strict
-- Client ambience maths for tag-driven world dressing (#777): DriftCloud models drift on
-- a wind vector and wrap inside a bounds box; Sway, Spin, Bob and Pulse cycle forever.
-- Pure functions so Lune tests them without a client; the client animator applies them.
local Arc = require("./Arc")

local Ambience = {}

export type Point = Arc.Point

-- Wrap `x` inside [min, max): drifting past one edge re-enters on the opposite side.
function Ambience.wrap(x: number, min: number, max: number): number
	local width = max - min
	if width <= 0 then
		return min
	end
	return (x - min) % width + min
end

-- A cloud's next position after `dt` seconds at `wind` studs/s, wrapped in the box.
function Ambience.drift(pos: Point, wind: Point, dt: number, min: Point, max: Point): Point
	return {
		X = Ambience.wrap(pos.X + wind.X * dt, min.X, max.X),
		Y = Ambience.wrap(pos.Y + wind.Y * dt, min.Y, max.Y),
		Z = Ambience.wrap(pos.Z + wind.Z * dt, min.Z, max.Z),
	}
end

-- Sway: a rocking angle in degrees around the rest pose. Bob: a vertical offset in
-- studs. Both are pendulum cycles; the tags name different dressing.
function Ambience.sway(seed: number, time: number, amplitude: number, speed: number): number
	return amplitude * math.sin(time * speed + seed)
end
Ambience.bob = Ambience.sway

-- Spin: a constant rotation in degrees, wrapped to [0, 360).
function Ambience.spin(seed: number, time: number, speed: number): number
	return (time * speed + seed) % 360
end

-- Pulse: transparency oscillating between `low` and `high` (each 0..1).
function Ambience.pulse(
	seed: number,
	time: number,
	low: number,
	high: number,
	speed: number
): number
	return (low + high) / 2 + (high - low) / 2 * math.sin(time * speed + seed)
end

return Ambience
