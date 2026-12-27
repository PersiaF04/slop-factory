--!strict
-- LevelBar (#1139, part of #1131): the pure rules of the HUD's bow-tail level bar. One clipped
-- fill runs along a kite string toward the next level's price, with a light shimmer moving
-- through it. Paper bows sit along the string at even steps, flutter in the wind and pop when
-- the fill reaches them. A level-up flashes the bar and stamps "LEVEL 12!" over it. The server
-- sets the Upgrade attribute and the balance; this only decides how the bar shows them.
-- Require-free, so Lune specs load it as is.

local LevelBar = {}

-- Player-facing strings (the HardcodedUi gate, #156): one table so it can be translated.
LevelBar.TEXT = table.freeze({
	stamp = "LEVEL %d!", -- the HUD's Lv (the Upgrade attribute + 1)
})

LevelBar.BOWS = 0 -- bows along the string: none (Persia, 12-26: they read as clutter)
LevelBar.FLUTTER = 6 -- most degrees a bow swings either way in full wind
-- The shimmer: a band sweeps along the fill for `sweep` s, then the fill rests for `rest` s.
LevelBar.SHIMMER = table.freeze({ sweep = 0.9, rest = 1.8 })
LevelBar.STAMP_HOLD = 1.1 -- seconds the stamp stays readable before it fades
LevelBar.STAMP_FROM = 1.5 -- the stamp's slam starts at this scale and lands at 1
LevelBar.STAMP_TILT = -6 -- degrees, a hand-pressed stamp is never quite square
LevelBar.CONFETTI = 4 -- flecks from the stamp; the #1185 card throws the big burst

-- Where bow `i` of `count` sits along the string, as a fraction of its length.
function LevelBar.at(i: number, count: number): number
	return i / count
end

-- The bows a fill change reaches: indices whose spot lies in (from, to]. A drop (the price
-- was paid, or a rebirth) reaches none: the bows just empty with the fill.
function LevelBar.crossed(from: number, to: number, count: number): { number }
	local out = {}
	if to <= from then
		return out
	end
	for i = 1, count do
		local x = LevelBar.at(i, count)
		if x > from + 1e-9 and x <= to + 1e-9 then
			table.insert(out, i)
		end
	end
	return out
end

-- Is bow `i` reached at `progress`?
function LevelBar.reached(i: number, count: number, progress: number): boolean
	return progress + 1e-9 >= LevelBar.at(i, count)
end

-- The shimmer band's UIGradient.Offset.X at clock `t`: it sweeps -1 -> 1 across the fill,
-- then waits off the bar at -1 (so a still frame never shows a band stuck halfway).
function LevelBar.shimmer(t: number): number
	local s = LevelBar.SHIMMER
	local phase = t % (s.sweep + s.rest)
	if phase >= s.sweep then
		return -1
	end
	return -1 + 2 * phase / s.sweep
end

-- Bow `i`'s rotation at clock `t` in `wind` (0..1): each bow on its own phase, so the tail
-- ripples rather than swinging as one stiff piece.
function LevelBar.flutter(i: number, t: number, wind: number): number
	local w = math.clamp(wind, 0, 1)
	return LevelBar.FLUTTER * w * math.sin(2 * math.pi * (t * 0.7 + i * 0.29))
end

-- The stamp's text for the HUD level `level` (already the attribute + 1).
function LevelBar.stamp(level: number): string
	return string.format(LevelBar.TEXT.stamp, level)
end

return table.freeze(LevelBar)
