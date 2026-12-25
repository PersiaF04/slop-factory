--!strict
-- Distance and speed sanity checks, named speed multipliers and a stamina sprint. Positions
-- are anything with X, Y, Z (Vector3 in game). The named multipliers and the stamina-backed
-- sprint follow luaupawed/roblox-movement-system (MIT, Copyright (c) 2026 luaupawed).

export type Point = { X: number, Y: number, Z: number }

export type Stamina = { value: number, wait: number, sprinting: boolean }

local Movement = {}

-- The fastest any character may move, in studs/s: `speed` never sets more, and the server's
-- `plausible` checks use it as their limit.
Movement.MAX_SPEED = 60
-- Stamina is 0..1: a full bar sprints 4 s, waits 1 s after a sprint, refills in 5 s, and an
-- emptied bar lets the player sprint again only above 20%.
Movement.SPRINT = { drain = 0.25, regen = 0.2, delay = 1, resume = 0.2 }

-- WalkSpeed from a base and named multipliers (`{ SpeedPass = 1.5, Mud = 0.5 }`), so systems
-- set and clear their own entry instead of overwriting each other. Clamped to 0..MAX_SPEED.
function Movement.speed(base: number, multipliers: { [string]: number }): number
	local total = base
	for _, factor in multipliers do
		total *= factor
	end
	return math.clamp(total, 0, Movement.MAX_SPEED)
end

-- Roblox's default WalkSpeed; multipliers scale it.
Movement.BASE_SPEED = 16
-- The sprint's own multiplier while the bar lasts.
Movement.SPRINT_FACTOR = 1.4

-- Named multipliers from a Humanoid's attributes: `SpeedPass12 = 1.5` is the entry `Pass12`.
-- The server sets its sources there, so the client's sprint stacks with them.
function Movement.fromAttributes(attributes: { [string]: any }): { [string]: number }
	local multipliers = {}
	for key, value in attributes do
		local name = string.match(key, "^Speed(%w+)$")
		if name and type(value) == "number" then
			multipliers[name] = value
		end
	end
	return multipliers
end

function Movement.fresh(): Stamina
	return { value = 1, wait = 0, sprinting = false }
end

-- One step of the sprint: `wants` is the sprint input. Draining stops the sprint at 0; a
-- stopped sprint restarts once the bar is past `resume`, and it refills after `delay`.
function Movement.stamina(state: Stamina, wants: boolean, dt: number): Stamina
	local rules = Movement.SPRINT
	local can = state.value > 0 and (state.sprinting or state.value > rules.resume)
	if wants and can then
		local value = math.max(0, state.value - rules.drain * dt)
		return { value = value, wait = rules.delay, sprinting = value > 0 }
	end
	if state.wait > 0 then
		return { value = state.value, wait = math.max(0, state.wait - dt), sprinting = false }
	end
	return { value = math.min(1, state.value + rules.regen * dt), wait = 0, sprinting = false }
end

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
