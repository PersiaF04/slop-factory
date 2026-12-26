--!strict
-- Paper-craft sky kit (#852 C): the shape maths behind a cut-paper HUD, kept free of Roblox
-- so Lune specs can check it. Panels are torn-paper kite sails (a cut edge, a slight tilt, a
-- stitched outline) hung on string that sways in the wind; the level bar is a kite tail of
-- bows that fills bow by bow. Ui builds the instances from these numbers. Every shape comes
-- from a seed (the panel's name), so a sail keeps the same tear and lean every session.

local PaperCraft = {}

PaperCraft.TILT = 3 -- most degrees a sail leans either way
PaperCraft.MIN_TILT = 1 -- least lean, so every sail visibly hangs off true
PaperCraft.NOTCH = { min = 2, max = 6 } -- px depth of a torn-edge notch at UIScale 1
PaperCraft.STEP = 12 -- px between notches along a torn edge
PaperCraft.SWAY = 4 -- most degrees a string swings in full wind

-- A stable 0..1 value for (seed, i). Polynomial string hash, kept under 2^31 so the maths
-- stays exact in doubles on every machine.
local function unit(seed: string, i: number): number
	local h = 7 + i * 977
	for k = 1, #seed do
		h = (h * 31 + string.byte(seed, k)) % 2147483647
	end
	h = (h * 48271) % 2147483647 -- one Lehmer step spreads short seeds
	return h / 2147483647
end

-- Degrees the sail named `seed` leans: between MIN_TILT and TILT, left or right.
function PaperCraft.tilt(seed: string): number
	local u = unit(seed, 0)
	local sign = if u < 0.5 then -1 else 1
	local mag = PaperCraft.MIN_TILT + (PaperCraft.TILT - PaperCraft.MIN_TILT) * ((u * 2) % 1)
	return sign * math.floor(mag * 10 + 0.5) / 10
end

-- Notch depths (px) along a torn edge `width` px long: one per STEP, at least two, each within
-- NOTCH and never equal to its neighbour, so the edge reads as cut paper rather than a line.
function PaperCraft.tear(seed: string, width: number): { number }
	local count = math.max(2, math.ceil(width / PaperCraft.STEP))
	local span = PaperCraft.NOTCH.max - PaperCraft.NOTCH.min
	local depths = {}
	for i = 1, count do
		local d = PaperCraft.NOTCH.min + math.floor(unit(seed, i) * (span + 1))
		d = math.min(d, PaperCraft.NOTCH.max)
		if d == depths[i - 1] then
			d = if d < PaperCraft.NOTCH.max then d + 1 else d - 1
		end
		depths[i] = d
	end
	return depths
end

-- Stitch dashes along an edge `length` px long: { from, to } offsets, `dash` px each with `gap`
-- px between, centred so both ends keep the same margin.
function PaperCraft.stitches(length: number, dash: number, gap: number): { { number } }
	local n = math.floor((length + gap) / (dash + gap))
	local used = n * dash + math.max(n - 1, 0) * gap
	local at = (length - used) / 2
	local out = {}
	for _ = 1, n do
		table.insert(out, { at, at + dash })
		at += dash + gap
	end
	return out
end

-- The string's swing in degrees at time `t` (s) for wind 0..1: a slow sine, half a cycle a
-- second, its phase from the seed so neighbouring strings never swing in step.
function PaperCraft.sway(seed: string, t: number, wind: number): number
	local w = math.clamp(wind, 0, 1)
	return PaperCraft.SWAY * w * math.sin(2 * math.pi * (t * 0.5 + unit(seed, 1)))
end

-- The level bar as a tail of `count` bows: how many are full, and how far the next one is.
function PaperCraft.bows(progress: number, count: number): { full: number, part: number }
	local filled = math.clamp(progress, 0, 1) * count
	local full = math.floor(filled + 1e-9)
	return { full = full, part = if full >= count then 0 else filled - full }
end

PaperCraft.WIND = 0.3 -- how far a journey path winds above and below its centre line (of height)

-- Where `count` nodes sit on a winding journey path: { x, y } as fractions of its box. x steps
-- evenly from 0 to 1; y swings one and a half waves around the middle, so the path snakes
-- across the HUD like a kite tail rather than running in a straight bar.
function PaperCraft.winding(count: number): { { number } }
	local out = {}
	for i = 1, count do
		local f = if count > 1 then (i - 1) / (count - 1) else 0.5
		table.insert(out, { f, 0.5 - PaperCraft.WIND * math.sin(3 * math.pi * f) })
	end
	return out
end

-- The first of `size` nodes a journey path shows, out of `total`, for the next node to claim
-- (nil once all are claimed): one claimed node stays in view behind the next, and the window
-- never runs past the end of the track.
function PaperCraft.journeyStart(nextNode: number?, total: number, size: number): number
	local last = math.max(1, total - size + 1)
	return if nextNode then math.clamp(nextNode - 1, 1, last) else last
end

return PaperCraft
