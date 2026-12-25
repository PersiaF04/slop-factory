--!strict
-- Rng HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.

local function slot(w: number, h: number, x: number, y: number, ax: number, ay: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay } }
end
-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number): any
	local s = slot(w, h, x, y, 0.5, 1)
	s.tap = true
	return s
end

local store = tap(0.14, 0.07, 0.09, 0.84) -- bottom row, one per pass and product
store.step, store.count = { 0.15, 0 }, 3 -- passes and products in Config.monetization

return {
	banner = slot(0.5, 0.07, 0.5, 0.02, 0.5, 0),
	status = slot(0.4, 0.04, 0.5, 0.1, 0.5, 0),
	toast = slot(0.5, 0.05, 0.5, 0.15, 0.5, 0),
	goals = slot(0.4, 0.1, 0.5, 0.21, 0.5, 0),
	card = slot(1, 0.3, 0.5, 0.35, 0.5, 0),
	board = slot(0.22, 0.55, 0.02, 0.2, 0, 0),
	shelf = slot(0.22, 0.55, 0.98, 0.2, 1, 0),
	roll = tap(0.3, 0.12, 0.5, 0.96),
	auto = tap(0.14, 0.07, 0.74, 0.93),
	store = store,
}
