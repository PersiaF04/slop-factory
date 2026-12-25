--!strict
-- Tame HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.
-- Only the core loop is on screen at join: status, goals, the surge banner, the taming
-- meter with its Stop, and the menu row; the menu panels share one slot, open one at a time.

local function slot(w: number, h: number, x: number, y: number, ax: number, ay: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay } }
end
-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number): any
	local s = slot(w, h, x, y, 0.5, 1)
	s.tap = true
	return s
end

local menu = tap(0.23, 0.09, 0.125, 1)
menu.step, menu.count = { 0.25, 0 }, 4 -- Rules.MENU, left to right

return {
	status = slot(0.6, 0.06, 0.5, 0, 0.5, 0),
	goals = slot(0.6, 0.065, 0.5, 0.07, 0.5, 0),
	surge = slot(0.5, 0.04, 0.5, 0.145, 0.5, 0),
	hint = slot(0.5, 0.07, 0.5, 0.195, 0.5, 0), -- where OnboardingHint draws at this top edge
	meter = slot(0.6, 0.04, 0.5, 0.71, 0.5, 0),
	stop = tap(0.4, 0.1, 0.5, 0.88),
	menu = menu,
	panel = slot(0.9, 0.42, 0.5, 0.275, 0.5, 0), -- the open menu panel
}
