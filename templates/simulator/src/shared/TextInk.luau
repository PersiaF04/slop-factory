--!strict
-- TextInk (Persia, 12-27: "any thick black font text needs removing and replaced"): the one
-- rule for dark label text, which 43 UI modules each chose for themselves. Dark text keeps
-- its ink only on a light card, and never wears a dark outline there (that was the blob).
-- Anywhere else (a coloured button, a chip, an image, the open world) it turns white with a
-- thin ink outline: the Claim button's look Persia approved.
--
--   local look = TextInk.decide("#1e223c", "#3fbf5a") -- { text = "#ffffff", outline = 1.5 }
local Theme = require("./Theme")

local TextInk = {}

TextInk.DARK = 0.08 -- text below this luminance is "dark" (ink is 0.017)
TextInk.CARD = 0.7 -- a fill at or above this luminance is a light card (paper, white)
TextInk.OUTLINE = 1.5 -- px: the white label's ink outline
TextInk.SMALL = 18 -- text below this size takes a 1 px outline, or the ink swamps the letters

export type Look = { text: string?, outline: number? }

-- What a label with `text` over `fill` (nil: an image or nothing behind it) should change to.
-- text = nil keeps the colour; outline = 0 removes a dark outline, nil leaves outlines alone.
function TextInk.decide(text: string, fill: string?): Look
	if Theme.luminance(text) >= TextInk.DARK then
		return {}
	elseif fill and Theme.luminance(fill) >= TextInk.CARD then
		return { outline = 0 }
	end
	return { text = Theme.base.chalk, outline = TextInk.OUTLINE }
end

-- The outline for white text of `size`.
function TextInk.outlineFor(size: number): number
	return if size < TextInk.SMALL then 1 else TextInk.OUTLINE
end

return table.freeze(TextInk)
