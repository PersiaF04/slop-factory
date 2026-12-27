--!strict
-- Sheet (#1197): on a portrait screen every menu card is a bottom sheet. It spans the safe
-- area's width and hangs from its bottom edge, so its rows and close sit in thumb reach. A
-- grab handle on top drags it down, and it closes when it travels far or fast enough.
-- Landscape keeps the centred card (Slots.panel). The rules are pure numbers, so Lune specs them;
-- client/ui/PanelSheet applies them.

local Sheet = {}

-- Slots.sheet's height, as a share of the safe area. At 0.72 the whole sheet, handle and close
-- included, sits below a phone's top third, the thumb's stretch zone (THUMB), and the HUD's
-- counters still show above it.
Sheet.HEIGHT = 0.72
Sheet.THUMB = 1 / 3
-- px: an upright tablet gets a centred sheet, not one stretched edge to edge.
Sheet.MAX_WIDTH = 600
-- A release closes the sheet past this share of its height, or on a downward flick this fast (px/s).
Sheet.DISMISS = 0.3
Sheet.FLICK = 1100
-- Dragged up past its rest, the sheet moves a quarter of the finger's travel, and no more than
-- LIFT px, then springs back.
Sheet.RUBBER = 0.25
Sheet.LIFT = 24
-- The grab handle: a 44 pt hit strip across the top, around a short paper tab.
Sheet.HANDLE = table.freeze({ hit = 44, tabWidth = 56, tabHeight = 6 })
-- The scrim behind an open sheet: ink at this transparency, so the HUD still reads through it.
Sheet.DIM = 0.55

-- Taller than wide: a phone held upright, or a tablet on its side.
function Sheet.portrait(width: number, height: number): boolean
	return height > width
end

-- The card's slot for the screen's orientation: `sheet` when upright, else `panel`.
function Sheet.slot(portrait: boolean, sheet: any, panel: any): any
	return if portrait then sheet else panel
end

-- The UISizeConstraint cap { width, height } in px for the orientation. Landscape keeps the
-- card's square `panelMax` cap; a sheet caps only its width.
function Sheet.cap(portrait: boolean, panelMax: number): { number }
	return if portrait then { Sheet.MAX_WIDTH, math.huge } else { panelMax, panelMax }
end

-- The sheet's offset below its rest (px) for a finger `dy` px below where the drag began.
-- Downward it follows the finger to `height`. Upward it gives a little, up to LIFT.
function Sheet.follow(dy: number, height: number): number
	if dy >= 0 then
		return math.min(dy, height)
	end
	return math.max(dy * Sheet.RUBBER, -Sheet.LIFT)
end

-- On release: "close" past DISMISS of its height or on a downward flick, else "open" (it
-- springs back). An upward flick always keeps it open.
function Sheet.release(offset: number, velocity: number, height: number): "close" | "open"
	if velocity <= -Sheet.FLICK then
		return "open"
	end
	if velocity >= Sheet.FLICK or offset >= height * Sheet.DISMISS then
		return "close"
	end
	return "open"
end

-- Finger speed (px/s, down is positive) over the last move. A zero or negative dt reads 0.
function Sheet.speed(dy: number, dt: number): number
	return if dt > 0 then dy / dt else 0
end

return table.freeze(Sheet)
