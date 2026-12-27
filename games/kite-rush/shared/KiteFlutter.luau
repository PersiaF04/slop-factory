--!strict
-- KiteFlutter (#1217, part of #1175): the kite's own motion in the wind. The sail flutters,
-- with a quick pitch-and-yaw shimmer, and the tail waves. Both grow with the wind
-- (KiteString.wind: calm 0.35 up to a gale at 1): a calm kite only ripples, a gale snaps it.
-- Under reduced motion or Effects: Lite the sail holds still and the tail hangs straight.
--
--   local pitch, yaw = KiteFlutter.sail(t, seed, wind, still)
--   local wave = KiteFlutter.tail(t, i, seed, wind, still)  -- studs sideways, bow i of the tail
local KiteFlutter = {}

KiteFlutter.TUNING = table.freeze({
	flutter = 6, -- degrees of sail shimmer at a gale
	ripple = 0.25, -- the share of it left at no wind
	fast = 13, -- radians a second of the shimmer's two beats, out of step
	faster = 21,
	tail = 0.6, -- studs per bow of the tail's wave at calm (the old fixed wave)
	gale = 1.6, -- times that at a gale
	tailSpeed = 4, -- radians a second the wave runs down the tail (fixed: a speed that moved
	-- with the wind would jump the phase, since `t` is the running clock)
	lag = 0.8, -- radians between neighbouring bows
})

KiteFlutter.CALM = 0.35 -- KiteString.TUNING.calm: the wind with no streak and no gust (spec-checked)

-- 0 at calm, 1 at a gale; below calm counts as calm.
local function strength(wind: number): number
	return math.clamp((wind - KiteFlutter.CALM) / (1 - KiteFlutter.CALM), 0, 1)
end

-- The sail's shimmer in radians: (pitch, yaw).
function KiteFlutter.sail(t: number, seed: number, wind: number, still: boolean?): (number, number)
	if still then
		return 0, 0
	end
	local k = KiteFlutter.TUNING
	local a = math.rad(k.flutter) * (k.ripple + (1 - k.ripple) * strength(wind))
	local pitch = a * (0.6 * math.sin(t * k.fast + seed) + 0.4 * math.sin(t * k.faster + seed * 2))
	local yaw = a * 0.5 * math.sin(t * k.faster * 0.8 + seed * 3)
	return pitch, yaw
end

-- Bow `i`'s sideways wave in studs: a ripple running down the tail, wider further down.
function KiteFlutter.tail(t: number, i: number, seed: number, wind: number, still: boolean?): number
	if still then
		return 0
	end
	local k = KiteFlutter.TUNING
	local reach = k.tail * (1 + (k.gale - 1) * strength(wind))
	return math.sin(t * k.tailSpeed - i * k.lag + seed) * reach * i
end

return KiteFlutter
