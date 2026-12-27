--!strict
-- Stage (#1198): the HUD's box on tablets, 1440p and ultrawide. Every HUD slot is a Scale share
-- of it, and its UIScale (Stage.scale, never under 1) grows the pixel caps (menu buttons
-- 170x50, Train 280x76, text 14-28) with the screen. Before the UIScale the box is 1/scale of
-- the layer, so slots land where Fit measured them. Big screens wider than MAX_ASPECT (21:9)
-- get a centred box at it; phones keep every pixel (Fit lays out their 2.4:1). Pure numbers.

local Stage = {}

Stage.MAX_ASPECT = 2 -- widest HUD box: 16:9 and 16:10 fit whole, 21:9 is pillared
Stage.WIDE_FROM = 600 -- px short side of the safe area; under it is a phone, never pillared
Stage.MIN_SCALE = 1 -- never shrink: the 44 pt touch floors and 14 px text are absolute

export type Box = {
	width: number, -- Scale of the layer, before the UIScale
	height: number,
	scale: number, -- the UIScale
}

-- The phone layout is the reference on every screen (Persia, 12-27): the HUD is drawn at the
-- iPhone's size and scaled by the safe area's short side over REFERENCE, so a laptop or a TV
-- shows the phone's layout bigger instead of stretching it (fit's MIN_SCALE keeps phones at 1).
Stage.REFERENCE = 388 -- px: the iPhone 14 landscape safe area's short side

function Stage.scale(viewport: { X: number, Y: number }): number
	return math.min(viewport.X, viewport.Y) / Stage.REFERENCE
end

-- The box for a safe area of `w` x `h` px, given Stage.scale (or Layout.scale) for it.
function Stage.fit(w: number, h: number, layoutScale: number): Box
	if w <= 0 or h <= 0 then
		return { width = 1, height = 1, scale = 1 } -- before first layout
	end
	local scale = math.max(Stage.MIN_SCALE, layoutScale)
	local share = 1
	if math.min(w, h) >= Stage.WIDE_FROM and w > h * Stage.MAX_ASPECT then
		share = h * Stage.MAX_ASPECT / w
	end
	return { width = share / scale, height = 1 / scale, scale = scale }
end

return table.freeze(Stage)
