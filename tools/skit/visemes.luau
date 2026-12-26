--!strict
-- Skit lip-sync (#982 part 3): ElevenLabs character timings -> timed FaceControls
-- keyframes a Studio runner plays on a dynamic head. Pure maths, no Roblox types:
-- each frame is { t, face = { JawDrop, Funneler, LipsTogether, MouthStretch } } with
-- every control present, plus blink and brow frames on top.
local Visemes = {}

Visemes.CONTROLS = { "JawDrop", "Funneler", "LipsTogether", "MouthStretch" }

-- Character -> the face it shapes: open vowels drop the jaw (a/o wide, e/i less), rounded
-- sounds funnel, bilabials close the lips, the rest stretch a little. Anything else
-- (spaces, punctuation) rests closed.
local function weights(c: string): (number, number, number, number)
	local lower = string.lower(c)
	if lower == "a" or lower == "o" then
		return 0.85, 0, 0, 0.2
	elseif lower == "e" or lower == "i" or lower == "y" then
		return 0.45, 0, 0, 0.5
	elseif lower == "u" or lower == "w" or lower == "q" then
		return 0.25, 0.9, 0, 0
	elseif lower == "b" or lower == "m" or lower == "p" then
		return 0, 0, 1, 0
	elseif string.find("fvlsztdnrcgkhjx", lower, 1, true) then
		return 0.15, 0, 0, 0.55
	end
	return 0, 0, 0, 0
end

local function frame(t: number, a: number, b: number, c: number, d: number): any
	return { t = t, face = { JawDrop = a, Funneler = b, LipsTogether = c, MouthStretch = d } }
end

-- Character timings -> mouth frames: each char's midpoint holds its shape; a gap over
-- ~0.12s (pauses between words) first rests the mouth closed.
function Visemes.mouth(chars: { any }): { any }
	local frames = {}
	local prev = 0
	for _, ch in chars do
		if ch.t0 - prev > 0.12 then
			table.insert(frames, frame(prev + 0.02, 0, 0, 0, 0))
		end
		table.insert(frames, frame((ch.t0 + ch.t1) / 2, weights(ch.c)))
		prev = ch.t1
	end
	return frames
end

Visemes.BLINK_EVERY = 2.7 -- seconds between idle blinks, deterministic
Visemes.BLINK_LEN = 0.16

-- Idle blinks: eyes close for ~0.16s every BLINK_EVERY seconds, from 1.2s in (so the
-- opening beat keeps eye contact). { t, face = { LeftEyeClosed, RightEyeClosed } }.
function Visemes.blinks(chars: { any }): { any }
	local frames = {}
	local last = chars[#chars] and chars[#chars].t1 or 0
	local at = 1.2
	while at < last do
		table.insert(frames, { t = at, face = { LeftEyeClosed = 1, RightEyeClosed = 1 } })
		table.insert(
			frames,
			{ t = at + Visemes.BLINK_LEN, face = { LeftEyeClosed = 0, RightEyeClosed = 0 } }
		)
		at += Visemes.BLINK_EVERY
	end
	return frames
end

-- A "!" or "?" raises both brows for 0.4s over that character's time.
function Visemes.brows(chars: { any }): { any }
	local frames = {}
	for _, ch in chars do
		if ch.c == "!" or ch.c == "?" then
			local raise = { LeftBrowRaiser = 0.8, RightBrowRaiser = 0.8 }
			table.insert(frames, { t = ch.t0, face = raise })
			table.insert(
				frames,
				{ t = ch.t1 + 0.4, face = { LeftBrowRaiser = 0, RightBrowRaiser = 0 } }
			)
		end
	end
	return frames
end

-- The whole face track: mouth + blinks + brows merged by time.
function Visemes.track(chars: { any }): { any }
	local frames = Visemes.mouth(chars)
	for _, f in Visemes.blinks(chars) do
		table.insert(frames, f)
	end
	for _, f in Visemes.brows(chars) do
		table.insert(frames, f)
	end
	table.sort(frames, function(a, b)
		return a.t < b.t
	end)
	return frames
end

return Visemes
