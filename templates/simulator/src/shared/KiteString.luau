--!strict
-- World juice on the kite (#1143): how the kite string hangs. The wind (0 calm .. 1 a gale)
-- comes from the pull streak (GustCombo) and swells as a gust passes overhead (Gust.ribbon),
-- the same reading the HUD's sail cords use. A calm string sags into a deep curve, a strong
-- wind pulls it nearly straight, and a tug (a tap, #1137) snaps it taut for a moment before it
-- springs back (Motion.spring). Pure numbers: client/KiteWorld draws them; nothing is sent.
local KiteString = {}

KiteString.TUNING = {
	calm = 0.35, -- the wind with no streak and no gust, as the sail cords read it
	perCombo = 1 / 24, -- each Perfect in a row adds this much
	swell = 0.3, -- a gust right overhead adds up to this much
	follow = 4, -- how fast a drawn string eases toward a new wind, per second
	slack = 0.22, -- the sag at calm, as a share of the string's length
	taut = 0.03, -- the sag at a gale: never a dead-straight rod
	thin = 0.07, -- the string's width in studs, slack ..
	thick = 0.11, -- .. to fully taut (a tight string reads a touch bolder)
	tugCap = 1, -- tugs stack, but never past this
	trail = 0.3, -- seconds the tail's streamer lingers: a short flick, not a ribbon
	far = 160, -- studs: another flyer's string past this keeps its last shape
	motes = 8, -- wind motes a second at a gale (the low-end particle budget)
	moteSpeed = { 4, 16 }, -- studs a second at calm .. a gale
}

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- The wind now: `combo` is the GustCombo attribute, `ribbon` the gust's place on its sweep
-- (Gust.ribbon: -1 .. 1, 0 overhead) or nil with no gust near.
function KiteString.wind(combo: number?, ribbon: number?): number
	local t = KiteString.TUNING
	local swell = if ribbon then (1 - math.min(math.abs(ribbon), 1)) * t.swell else 0
	return math.clamp(t.calm + (combo or 0) * t.perCombo + swell, 0, 1)
end

-- A tug of `strength` (0..1) on top of whatever pull is still held; capped.
function KiteString.tug(held: number, strength: number): number
	return math.min(held + math.clamp(strength, 0, 1), KiteString.TUNING.tugCap)
end

-- The string's shape for a `length`-stud string: `sag`, how far its middle hangs below the
-- straight line (studs, the Beam's CurveSize along a downward axis), and its `width`.
function KiteString.shape(
	wind: number,
	held: number,
	length: number
): { sag: number, width: number }
	local t = KiteString.TUNING
	local pull = math.clamp(wind + held, 0, 1)
	return {
		sag = math.max(length, 0) * lerp(t.slack, t.taut, pull),
		width = lerp(t.thin, t.thick, pull),
	}
end

-- One drawn frame of a kite: whether its tail streamer runs (`juice`: Motion's gate and not
-- low end), whether the string's shape is recomputed (always for your own or a string never drawn yet; a
-- distant flyer's keeps its last), and whether it wears the local tug (yours, juice on).
function KiteString.frame(
	juice: boolean,
	mine: boolean,
	distance: number,
	drawn: boolean
): { streamer: boolean, update: boolean, tugged: boolean }
	return {
		streamer = juice,
		update = mine or not drawn or distance <= KiteString.TUNING.far,
		tugged = mine and juice,
	}
end

-- Ambient wind motes for this wind: how many a second and how fast they drift, and whether to
-- clear the ones already flying (they were on at `before` a second and are now off, so none
-- linger). Off (0) when effects are lite, motion is reduced or the device is low end.
function KiteString.motes(
	wind: number,
	on: boolean,
	before: number?
): { rate: number, speed: number, clear: boolean }
	local t = KiteString.TUNING
	local w = math.clamp(wind, 0, 1)
	local rate = if on then math.floor(t.motes * w + 0.5) else 0
	return {
		rate = rate,
		speed = lerp(t.moteSpeed[1], t.moteSpeed[2], w),
		clear = rate == 0 and (before or 0) > 0,
	}
end

return KiteString
