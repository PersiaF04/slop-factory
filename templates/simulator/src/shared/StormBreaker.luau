--!strict
-- Storm Breaker (#1756 P1), the Storm Piñata rebuilt as a server co-op boss. Every EVERY
-- seconds a WARN-second rumble, then the storm cloud fights for FIGHT seconds: a server-wide
-- HP pool scaled by the players present, three phases by HP left. Weak spots hop around the
-- cloud (a hit there is a crit, ×CRIT); the cloud answers with lightning telegraphs on the
-- plaza (a ring that strikes after its warn time: caught inside, you're stunned and can't
-- hit). The burst rains orbs: everyone who hit gets FLOOR, the rest splits by damage.
-- Everything is from the shared clock and a seed, so server, client and specs agree.
local rng = require("./Seeded")

local StormBreaker = {}

StormBreaker.EVERY = 300
StormBreaker.WARN = 30
StormBreaker.FIGHT = 90
StormBreaker.HP = 400 -- one player's pool; each more adds HP_STEP of it
StormBreaker.HP_STEP = 0.6
StormBreaker.CRIT = 3
StormBreaker.STUN = 1.5 -- seconds a strike stuns
StormBreaker.ARENA = 60 -- studs: strikes land within this of the plaza centre
StormBreaker.FLOOR = 10 -- orbs anyone who hit gets
StormBreaker.ORBS = 120 -- orbs a burst rains per player present
StormBreaker.PHASES =
	{ -- by HP left: weak spots, seconds per hop, seconds between strikes, ring radius, warn
		{ spots = 1, hop = 4, every = 8, radius = 10, warn = 1.5 },
		{ spots = 2, hop = 3, every = 6, radius = 12, warn = 1.2 },
		{ spots = 3, hop = 2, every = 4, radius = 14, warn = 1.0 },
	}

export type Spot = { yaw: number, pitch: number } -- on the cloud's surface, radians
export type Strike = { x: number, z: number, at: number, radius: number } -- at: seconds into the fight

-- The clock: "calm", "warn" or "fight", and seconds into that stretch.
function StormBreaker.state(now: number): (string, number)
	local into = now % StormBreaker.EVERY
	local fightAt = StormBreaker.EVERY - StormBreaker.FIGHT
	if into >= fightAt then
		return "fight", into - fightAt
	elseif into >= fightAt - StormBreaker.WARN then
		return "warn", into - (fightAt - StormBreaker.WARN)
	end
	return "calm", into
end

function StormBreaker.hp(players: number): number
	return math.floor(StormBreaker.HP * (1 + StormBreaker.HP_STEP * math.max(players - 1, 0)))
end

-- The phase (1..3) for `left` of `max` HP.
function StormBreaker.phase(left: number, max: number): number
	local share = left / max
	return if share > 2 / 3 then 1 elseif share > 1 / 3 then 2 else 3
end

-- The weak spots of `phase` at `t` seconds into the fight: each hops to a new seeded place
-- every `hop` seconds.
function StormBreaker.spots(seed: number, phase: number, t: number): { Spot }
	local p = StormBreaker.PHASES[phase]
	local hop = math.floor(t / p.hop)
	local out = {}
	for i = 1, p.spots do
		local r = rng(seed * 31 + phase * 977 + hop * 7919 + i)
		out[i] = { yaw = r() * 2 * math.pi, pitch = (r() - 0.5) * math.pi * 0.6 }
	end
	return out
end

-- The `k`th strike of `phase` (k from 1), landing `every` seconds apart from `start`.
function StormBreaker.strike(seed: number, phase: number, k: number, start: number): Strike
	local p = StormBreaker.PHASES[phase]
	local r = rng(seed * 17 + phase * 131 + k)
	local a, d = r() * 2 * math.pi, math.sqrt(r()) * StormBreaker.ARENA
	return { x = math.cos(a) * d, z = math.sin(a) * d, at = start + k * p.every, radius = p.radius }
end

-- Whether a player at (x, z) is caught by `strike`.
function StormBreaker.caught(strike: Strike, x: number, z: number): boolean
	return (x - strike.x) ^ 2 + (z - strike.z) ^ 2 <= strike.radius ^ 2
end

-- One hit's damage: a crit on a weak spot.
function StormBreaker.damage(onSpot: boolean): number
	return if onSpot then StormBreaker.CRIT else 1
end

-- The burst's orbs by player: FLOOR each for everyone who hit, the rest by damage share.
function StormBreaker.split(players: number, damage: { [any]: number }): { [any]: number }
	local total, sum, n = StormBreaker.ORBS * math.max(players, 1), 0, 0
	for _, d in damage do
		sum += d
		n += 1
	end
	local out, pool = {}, math.max(0, total - StormBreaker.FLOOR * n)
	for who, d in damage do
		out[who] = StormBreaker.FLOOR + (if sum > 0 then math.floor(pool * d / sum) else 0)
	end
	return out
end

return table.freeze(StormBreaker)
