--!strict
-- The Mega-Wurm fight (#1756 W1, #1164): the Wurm gets tells, a stagger and a weak spot. Every
-- time its head surfaces through the dunes a dust plume marks the spot TELL seconds ahead; a
-- glider caught in the breach is knocked. Teams that thread STAGGER_RINGS different head rings
-- inside STAGGER_WINDOW stagger it, exposing its plate for STAGGER_FOR seconds: plate hits deal
-- PLATE damage, not 1. The team's grade is a damage-free bar drained by knocks. Pure: the server
-- (Wurm.luau), the client (WurmView) and specs all read it, on WurmPath's shared clock.
local WurmPath = if game
	then require(game:GetService("ReplicatedStorage").Simulator.WurmPath)
	else require("./WurmPath")

local WurmFight = {}

WurmFight.SURFACE = 0 -- the head's height over the sand (WurmPath.floor) where it breaks through
WurmFight.TELL = 2 -- seconds of dust plume before a breach
WurmFight.BREACH_RADIUS = 14 -- studs round the breach a glider is knocked in
WurmFight.BREACH_HIT = 0.6 -- seconds after surfacing the breach still knocks
WurmFight.STAGGER_RINGS = 3 -- distinct head rings the team must thread...
WurmFight.STAGGER_WINDOW = 6 -- ...within this many seconds
WurmFight.STAGGER_FOR = 5 -- seconds the plate is exposed
WurmFight.PLATE = 5 -- damage a plate hit deals (a ring pass deals 1)
WurmFight.KNOCKS_PER = 2 -- knocks per raider the damage-free bar absorbs
WurmFight.STARS = { 0.33, 0.66 } -- bar left for 2 and 3 stars on a win

-- Breaches between `from` and `to`: the moments the head rises through the sand, sampled every
-- `step` seconds (default 0.1), each { at, x, z, tell = at - TELL }. `head(t)` is WurmPath.head
-- bound to the eruption's seed.
function WurmFight.breaches(head: (number) -> any, from: number, to: number, step: number?): { any }
	local dt, out = step or 0.1, {}
	local function over(p: any): number
		return p.Y - WurmPath.floor(p.X, p.Z)
	end
	local prev = over(head(from))
	local t = from + dt
	while t <= to do
		local p = head(t)
		if prev < WurmFight.SURFACE and over(p) >= WurmFight.SURFACE then
			table.insert(out, { at = t, x = p.X, z = p.Z, tell = t - WurmFight.TELL })
		end
		prev, t = over(p), t + dt
	end
	return out
end

-- Whether a glider at (x, z) is knocked by `breach` at `now`.
function WurmFight.knocked(breach: any, x: number, z: number, now: number): boolean
	local inTime = now >= breach.at and now <= breach.at + WurmFight.BREACH_HIT
	return inTime and (x - breach.x) ^ 2 + (z - breach.z) ^ 2 <= WurmFight.BREACH_RADIUS ^ 2
end

-- The team's ring log: { { ring, at } }. Staggered when the last STAGGER_WINDOW seconds hold
-- STAGGER_RINGS different rings; returns when the plate closes, or nil.
function WurmFight.stagger(log: { any }, now: number): number?
	local seen, count, last = {}, 0, 0
	for _, h in log do
		if now - h.at <= WurmFight.STAGGER_WINDOW and h.at <= now and not seen[h.ring] then
			seen[h.ring], count = true, count + 1
			last = math.max(last, h.at)
		end
	end
	if count < WurmFight.STAGGER_RINGS then
		return nil
	end
	return last + WurmFight.STAGGER_FOR
end

-- Damage for a hit: the plate while it's open, else a ring pass.
function WurmFight.damage(plateUntil: number?, now: number): number
	return if plateUntil and now < plateUntil then WurmFight.PLATE else 1
end

-- The damage-free bar (1 = no knocks) and the team's stars (0 on a loss).
function WurmFight.bar(knocks: number, players: number): number
	return math.max(0, 1 - knocks / (WurmFight.KNOCKS_PER * math.max(players, 1)))
end

function WurmFight.stars(won: boolean, knocks: number, players: number): number
	if not won then
		return 0
	end
	local left = WurmFight.bar(knocks, players)
	return if left >= WurmFight.STARS[2] then 3 elseif left >= WurmFight.STARS[1] then 2 else 1
end

return table.freeze(WurmFight)
