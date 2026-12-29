--!strict
-- Cutscene (#1216; #1215 builds on it): short keyframed camera beats for boss and event
-- moments. Pure: camera keys (eye and look as {x, y, z} offsets from the moment's anchor), a
-- length never over MAX, a caption and CameraFx cues. The server holds the player still for
-- `length`; the client samples the path each frame under letterbox bars, a caption and a skip.
local Cutscene = {}

Cutscene.MAX = 6 -- seconds: no beat ever runs longer (#1216)
Cutscene.REDUCED = 2.5 -- seconds: reduced motion holds one still frame this long instead
Cutscene.BARS = table.freeze({ size = 0.12, ease = 0.35 }) -- screen height per bar, seconds in/out
Cutscene.CAPTION = table.freeze({ from = 0.6, before = 0.4 }) -- seconds after start / before end
-- Player-facing text: a string table, LocalizationService-ready.
Cutscene.TEXT = table.freeze({
	keep = "The Iron Sovereign's keep descends!",
	breach = "The Mega-Wurm breaches the dunes!",
	rebirth = "Reborn on the wind!",
	skip = "Skip",
})

export type Vec = { x: number, y: number, z: number }
export type Key = { at: number, eye: Vec, look: Vec }
export type Beat = {
	id: string, -- its TEXT caption too
	length: number, -- seconds
	keys: { Key }, -- the first at 0
	drop: { height: number, time: number }?, -- the anchored model eases down into place
	cues: { { at: number, shake: number?, punch: number? } }?, -- CameraFx kicks
	glow: boolean?, -- the player's character glows (a leased Highlight)
}
local function v(x: number, y: number, z: number): Vec
	return { x = x, y = y, z = z }
end
local function key(at: number, eye: Vec, look: Vec): Key
	return { at = at, eye = eye, look = look }
end

Cutscene.BEATS = table.freeze({
	-- Patchwork Sky starts: from the hub side, the keep sinks out of the clouds onto its deck.
	-- The keep grew 1.8x (#1756), so the shots stand 1.8x back: the last clears its taller walls.
	keep = {
		id = "keep",
		length = 5.5,
		keys = {
			key(0, v(-270, 108, -432), v(0, 198, 0)),
			key(2.6, v(-144, 54, -306), v(0, 81, 0)),
			key(5.5, v(54, 32, -216), v(0, 22, 0)),
		},
		drop = { height = 198, time = 3.8 },
		cues = { { at = 3.8, shake = 1.2, punch = 3 } },
	},
	-- The Mega-Wurm breaches its pit: low on the rim, then tilting up as it bursts out.
	breach = {
		id = "breach",
		length = 4.5,
		keys = {
			key(0, v(0, 10, -175), v(0, 8, 0)),
			key(1.4, v(0, 14, -160), v(0, 30, 0)),
			key(4.5, v(55, 45, -150), v(0, 60, 0)),
		},
		cues = { { at = 1.2, shake = 2, punch = 5 } },
	},
	-- A rebirth: close on the player, then up their light into the sky.
	rebirth = {
		id = "rebirth",
		length = 4,
		keys = {
			key(0, v(0, 3, -12), v(0, 2.5, 0)),
			key(1.6, v(9, 10, -9), v(0, 8, 0)),
			key(4, v(0, 42, -7), v(0, 80, 0)),
		},
		cues = { { at = 0.3, punch = 4 } },
		glow = true,
	},
} :: { [string]: Beat })

-- The beat for a server-sent id, or nil for anything else (the client never trusts the wire).
function Cutscene.beat(id: any): Beat?
	return if type(id) == "string" then (Cutscene.BEATS :: any)[id] else nil
end

-- How long the beat plays: its length capped at MAX, or the REDUCED still.
function Cutscene.length(beat: Beat, reduced: boolean?): number
	return math.min(if reduced then Cutscene.REDUCED else beat.length, Cutscene.MAX)
end

function Cutscene.ease(f: number): number
	return (1 - math.cos(math.clamp(f, 0, 1) * math.pi)) / 2
end

local function lerp(a: Vec, b: Vec, f: number): Vec
	return v(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, a.z + (b.z - a.z) * f)
end
-- The eye and look offsets at `t` seconds: eased between the keys either side, held at the
-- ends. Reduced motion never moves: it holds the last key, the moment's final framing.
function Cutscene.sample(beat: Beat, t: number, reduced: boolean?): (Vec, Vec)
	local keys = beat.keys
	local last = keys[#keys]
	if reduced or t >= last.at then
		return last.eye, last.look
	end
	local i = 2
	while keys[i].at <= t do -- t < last.at, so this stops at the key after t
		i += 1
	end
	local a, b = keys[i - 1], keys[i]
	local f = Cutscene.ease((t - a.at) / (b.at - a.at))
	return lerp(a.eye, b.eye, f), lerp(a.look, b.look, f)
end

-- Studs the dropping model still sits above its place at `t` (quad out); 0 once landed,
-- without a drop, or under reduced motion.
function Cutscene.drop(beat: Beat, t: number, reduced: boolean?): number
	local d = beat.drop
	if d and not reduced then
		local f = 1 - math.clamp(t / d.time, 0, 1)
		return d.height * f * f
	end
	return 0
end

-- The letterbox at `t`: 0..1, easing in at the start and out over the end (snapped when reduced).
function Cutscene.bars(beat: Beat, t: number, reduced: boolean?): number
	local length = Cutscene.length(beat, reduced)
	if t < 0 or t >= length then
		return 0
	elseif reduced then
		return 1
	end
	local e = Cutscene.BARS.ease
	return Cutscene.ease(math.min(t / e, (length - t) / e, 1))
end

-- The caption while it reads, else nil.
function Cutscene.caption(beat: Beat, t: number, reduced: boolean?): string?
	local c = Cutscene.CAPTION
	local from = if reduced then 0 else c.from
	if t >= from and t < Cutscene.length(beat, reduced) - c.before then
		return (Cutscene.TEXT :: any)[beat.id]
	end
	return nil
end

return table.freeze(Cutscene)
