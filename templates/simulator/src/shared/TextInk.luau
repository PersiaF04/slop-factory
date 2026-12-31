--!strict
-- TextInk (Persia, 12-27: "any thick black font text needs removing and replaced"): the one
-- rule for dark label text, which 43 UI modules each chose for themselves. Dark text keeps
-- its ink only on a light card, and never wears a dark outline there (that was the blob).
-- Anywhere else (a coloured button, a chip, an image, the open world) it turns white with a
-- thin ink outline: the Claim button's look Persia approved. Light text already on a coloured
-- fill takes the same look (#1562): weight Medium and the thin outline in place of a thick one.
--
--   TextInk.decide("#1e223c", "#3fbf5a", 24) -- { text = "#ffffff", outline = 1.5, weight = "Medium" }
local Theme = require("./Theme")

local TextInk = {}

TextInk.DARK = 0.08 -- text below this luminance is "dark" (ink is 0.017)
TextInk.CARD = 0.7 -- a fill at or above this luminance is a light card (paper, white)
TextInk.OUTLINE = 1.5 -- px: the white label's ink outline
TextInk.SMALL = 18 -- text below this size takes a 1 px outline, or the ink swamps the letters
TextInk.MEDIUM = 14 -- px: white text this size or larger is Medium; smaller stays Bold (phone floor)

export type Look = { text: string?, outline: number?, weight: string? }

-- The weight for white text of `size`: Medium, or Bold under 14 px (12 px bold with a stroke).
function TextInk.weightFor(size: number): string
	return if size < TextInk.MEDIUM then "Bold" else "Medium"
end

-- What a label with `text` of `size` (default 18) over `fill` (nil: an image or nothing behind
-- it) should change to. text = nil keeps the colour; outline = 0 removes a dark outline, nil
-- leaves outlines alone; weight = nil leaves the font alone.
function TextInk.decide(text: string, fill: string?, size: number?): Look
	local px = size or TextInk.SMALL
	local onCard = fill ~= nil and Theme.luminance(fill) >= TextInk.CARD
	if Theme.luminance(text) >= TextInk.DARK then
		if fill == nil or onCard then
			return {}
		end
		return { outline = TextInk.outlineFor(px), weight = TextInk.weightFor(px) }
	elseif onCard then
		return { outline = 0 }
	end
	return {
		text = Theme.base.chalk,
		outline = TextInk.outlineFor(px),
		weight = TextInk.weightFor(px),
	}
end

-- The outline for white text of `size`.
function TextInk.outlineFor(size: number): number
	return if size < TextInk.SMALL then 1 else TextInk.OUTLINE
end

return table.freeze(TextInk)
