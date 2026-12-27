--!strict
-- PanelFold (#1207): one transition language for every menu card. A card opens with a paper
-- unfold: a blank cream sheet covers it and parts from the centre crease out to the card's top
-- and bottom edges, uncovering the printed face. It closes with a fold: the blank sheet folds its
-- halves in onto the crease and fades away. While a card is open the world behind it is dimmed
-- and softly blurred, and the scrim takes every tap so nothing reaches the world. The rules are
-- pure numbers, so Lune specs them; client/ui/PanelFx applies them on Motion's panel presets.

local Sheet = require("./Sheet")

local PanelFold = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Flaps = { top: Rect, bottom: Rect }
export type Haze = { dim: number, blur: number, focus: boolean }

-- The scrim's ink transparency: the bottom sheet's dim, so both orientations read the same.
PanelFold.DIM = Sheet.DIM
-- BlurEffect.Size (px) while a card is open: the world softens but its shapes still read.
PanelFold.BLUR = 6
-- DepthOfFieldEffect while a card is open: everything past the near field goes soft.
PanelFold.FOCUS = table.freeze({ far = 0.35, near = 0, distance = 0, radius = 8 })
-- The flaps' crease shading: the fold line's kraft, at this transparency, fading to clear.
PanelFold.SHADE = 0.4

-- The two halves of `card` meeting on its crease: the sheet lying shut over the whole card.
function PanelFold.shut(card: Rect): Flaps
	local half = card.h / 2
	return {
		top = { x = card.x, y = card.y, w = card.w, h = half },
		bottom = { x = card.x, y = card.y + half, w = card.w, h = card.h - half },
	}
end

-- Where the halves end up. "unfold": each shrinks to its own outer edge, so the card shows from
-- the crease outward. "fold": each shrinks onto the crease, the sheet folding flat to a line.
function PanelFold.parted(card: Rect, how: "unfold" | "fold"): Flaps
	local top, bottom = card.y, card.y + card.h
	if how == "fold" then
		top = card.y + card.h / 2
		bottom = top
	end
	return {
		top = { x = card.x, y = top, w = card.w, h = 0 },
		bottom = { x = card.x, y = bottom, w = card.w, h = 0 },
	}
end

-- The world's haze: dim only, no blur or focus on Effects: Lite (a low-end GPU's choice).
function PanelFold.haze(open: boolean, lite: boolean): Haze
	if not open then
		return { dim = 1, blur = 0, focus = false }
	end
	return { dim = PanelFold.DIM, blur = if lite then 0 else PanelFold.BLUR, focus = not lite }
end

-- The open card to sit the scrim under: the visible one drawn highest (ties keep the first).
function PanelFold.front(cards: { any }): any?
	local best = nil
	for _, card in cards do
		if card.Visible and (best == nil or card.ZIndex > best.ZIndex) then
			best = card
		end
	end
	return best
end

-- True when the card's box is worth folding: on screen and not collapsed to a line.
function PanelFold.drawn(card: Rect): boolean
	return card.w >= 1 and card.h >= 1
end

return table.freeze(PanelFold)
