--!strict
-- Adapted from https://github.com/fraktality/spr (MIT, Copyright (c) 2023 Fractality):
-- the damping-ratio and frequency (Hz) tuning model. The closed-form step below is
-- written for this codebase, so a large dt stays stable where an Euler step blows up.

local Spring = {}
Spring.__index = Spring

export type State = { position: number, velocity: number, damping: number, omega: number }
export type Spring = typeof(setmetatable({} :: State, Spring))

function Spring.new(position: number, damping: number, frequency: number): Spring
	if damping < 0 then
		error("Spring.new: damping must be >= 0", 2)
	end
	if frequency <= 0 then
		error("Spring.new: frequency must be > 0", 2)
	end
	return setmetatable(
		{ position = position, velocity = 0, damping = damping, omega = 2 * math.pi * frequency },
		Spring
	)
end

-- Integrate `dt` seconds toward `target` in place. Closed form for the underdamped
-- (d < 1), critically damped (d == 1) and overdamped (d > 1) cases.
function Spring.step(s: Spring, target: number, dt: number)
	local w, d = s.omega, s.damping
	local y, v = s.position - target, s.velocity
	if d < 1 then
		local a, b = d * w, w * math.sqrt(1 - d * d)
		local e = math.exp(-a * dt)
		local c, si = math.cos(b * dt), math.sin(b * dt)
		s.position = target + e * (y * c + (v + a * y) / b * si)
		s.velocity = e * (v * c - (w * w * y + a * v) / b * si)
	elseif d == 1 then
		local e = math.exp(-w * dt)
		local c = v + w * y
		s.position = target + e * (y + c * dt)
		s.velocity = e * (v - w * c * dt)
	else
		local q = math.sqrt(d * d - 1)
		local r1, r2 = -w * (d - q), -w * (d + q)
		local c2 = (v - r1 * y) / (r2 - r1)
		local c1 = y - c2
		local e1, e2 = math.exp(r1 * dt), math.exp(r2 * dt)
		s.position = target + c1 * e1 + c2 * e2
		s.velocity = c1 * r1 * e1 + c2 * r2 * e2
	end
end

-- Within `epsilon` (default 1e-4) of the target and barely moving.
function Spring.settled(s: Spring, target: number, epsilon: number?): boolean
	local eps = epsilon or 1e-4
	return math.abs(s.position - target) <= eps and math.abs(s.velocity) <= eps
end

return Spring
