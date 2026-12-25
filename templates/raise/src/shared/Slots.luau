--!strict
-- Raise HUD slots (device/Fit, #733): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item lays
-- them out at phone, tablet and console. Buttons are 44+ pt tap targets.

local function slot(w: number, h: number, x: number, y: number, ax: number, ay: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay } }
end
-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number): any
	local s = slot(w, h, x, y, 0.5, 1)
	s.tap = true
	return s
end
local function stack(s: any, dx: number, dy: number, count: number): any
	s.step, s.count = { dx, dy }, count
	return s
end

-- The open panel, beside the menu; `rows` entries tall, each a tap target.
local panel = slot(0.4, 0.5, 0.76, 0.2, 1, 0)
panel.rows = 4

return {
	header = slot(0.6, 0.06, 0.5, 0.01, 0.5, 0),
	growth = slot(0.6, 0.04, 0.5, 0.08, 0.5, 0),
	goals = slot(0.8, 0.04, 0.5, 0.13, 0.5, 0),
	-- One bar per care stat, down the left; specs keep to `count` stats.
	bars = stack(slot(0.3, 0.045, 0.02, 0.2, 0, 0), 0, 0.06, 3),
	-- The core loop: one care item per button along the bottom.
	items = stack(tap(0.3, 0.09, 0.18, 0.97), 0.32, 0, 3),
	release = tap(0.4, 0.07, 0.5, 0.86),
	-- The menu down the right: shop, wardrobe, daily, settings, boards. Each opens one panel.
	menu = stack(tap(0.2, 0.07, 0.88, 0.27), 0, 0.08, 5),
	panel = panel,
}
