--!strict
-- Sovereign Raid phases (#1756 A1): the hourly raid grows from "tap shields" into three phases
-- with roles. Shields (tap pads, as now), then Gears (carry a gear-core from the spawn to a
-- cannon while beams sweep the deck; a beam knocks your core loose), then Core (dive through
-- strike rings over the fortress, the dive skill crossing over). Each phase crowns an MVP by its
-- own measure. A Practice Raid runs the same phases at PRACTICE scale. Pure: server, HUD, specs.
local RaidPhases = {}

RaidPhases.ORDER = { "shields", "gears", "core" }
RaidPhases.CANNONS = 3
RaidPhases.CORES = 2 -- cores a cannon needs, plus one per CORES_PER players
RaidPhases.CORES_PER = 4
RaidPhases.CARRY_SPEED = 0.7 -- ×walk speed while carrying a core
RaidPhases.BEAMS = 2 -- sweeping beams, one more from BEAM_CROWD players
RaidPhases.BEAM_CROWD = 8
RaidPhases.BEAM_SPEED = 40 -- degrees a second
RaidPhases.BEAM_WIDTH = 12 -- degrees of arc a beam covers
RaidPhases.CORE_HP = 60 -- the core's HP per player
RaidPhases.STRIKE = { pass = 10, perfect = 18 } -- damage a strike ring deals
RaidPhases.PRACTICE = { hp = 0.5, reward = 0.25 } -- the anytime raid: weaker, smaller pay
RaidPhases.MEASURE = { shields = "taps", gears = "cores", core = "damage" } -- each phase's MVP stat

-- The phase after `phase`, or nil when the fortress has fallen.
function RaidPhases.after(phase: string): string?
	local i = table.find(RaidPhases.ORDER, phase)
	return if i then RaidPhases.ORDER[i + 1] else nil
end

-- Cores each cannon needs for `players` raiders.
function RaidPhases.cores(players: number): number
	return RaidPhases.CORES + players // RaidPhases.CORES_PER
end

function RaidPhases.beams(players: number): number
	return RaidPhases.BEAMS + (if players >= RaidPhases.BEAM_CROWD then 1 else 0)
end

-- Beam `b` of `n`'s angle in degrees at `t` seconds into the phase (spaced evenly, sweeping).
function RaidPhases.beam(b: number, n: number, t: number): number
	return (360 / n * (b - 1) + RaidPhases.BEAM_SPEED * t) % 360
end

-- Whether a raider standing at `angle` degrees round the deck is in any beam at `t`.
function RaidPhases.swept(angle: number, players: number, t: number): boolean
	local n = RaidPhases.beams(players)
	for b = 1, n do
		local off = math.abs((angle - RaidPhases.beam(b, n, t) + 180) % 360 - 180)
		if off <= RaidPhases.BEAM_WIDTH / 2 then
			return true
		end
	end
	return false
end

-- The Gears state: `carrying[player] = true`, `loaded[cannon] = cores`. Pick up, lose to a
-- beam, deliver: each returns whether it changed anything.
export type Gears = { carrying: { [any]: boolean }, loaded: { number } }

function RaidPhases.gears(): Gears
	local loaded = {}
	for c = 1, RaidPhases.CANNONS do
		loaded[c] = 0
	end
	return { carrying = {}, loaded = loaded }
end

function RaidPhases.pickup(g: Gears, who: any): boolean
	if g.carrying[who] then
		return false
	end
	g.carrying[who] = true
	return true
end

function RaidPhases.drop(g: Gears, who: any): boolean
	local had = g.carrying[who] == true
	g.carrying[who] = nil
	return had
end

function RaidPhases.deliver(g: Gears, who: any, cannon: number, players: number): boolean
	if
		not g.carrying[who]
		or not g.loaded[cannon]
		or g.loaded[cannon] >= RaidPhases.cores(players)
	then
		return false
	end
	g.carrying[who] = nil
	g.loaded[cannon] += 1
	return true
end

-- Gears is won when every cannon is loaded.
function RaidPhases.armed(g: Gears, players: number): boolean
	for _, n in g.loaded do
		if n < RaidPhases.cores(players) then
			return false
		end
	end
	return true
end

-- The Core's HP, practice or not.
function RaidPhases.coreHp(players: number, practice: boolean): number
	local hp = RaidPhases.CORE_HP * math.max(players, 1)
	return math.floor(hp * (if practice then RaidPhases.PRACTICE.hp else 1))
end

-- A phase's MVP from `stats[who] = { taps, cores, damage }`; ties go to the lower id.
function RaidPhases.mvp(phase: string, stats: { [any]: any }): any?
	local key, best, top = RaidPhases.MEASURE[phase], nil, 0
	for who, s in stats do
		local v = s[key] or 0
		if v > top or (v == top and v > 0 and best ~= nil and tostring(who) < tostring(best)) then
			best, top = who, v
		end
	end
	return best
end

return table.freeze(RaidPhases)
