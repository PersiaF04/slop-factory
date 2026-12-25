--!strict
-- Tame HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.
-- Only the core loop is on screen at join: status, goals, the surge banner and the bottom
-- row (the menu, with Stop in the middle while the meter runs); menu panels share one slot.
-- Text slots are measured (`text`: longest line, lines), so Fit also checks them unclipped
-- and apart at phone landscape and laptop sizes (#722).

local function slot(w: number, h: number, x: number, y: number, ax: number, ay: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay } }
end
local function text(s: any, chars: number, lines: number): any
	s.text = { chars, lines }
	return s
end

-- The bottom row, one button per Rules.MENU entry; 44 pt tall even on a landscape phone.
local row = text(slot(0.19, 0.142, 0.1, 1, 0.5, 1), 6, 1)
row.tap, row.step, row.count = true, { 0.2, 0 }, 5

return {
	status = text(slot(0.96, 0.115, 0.5, 0, 0.5, 0), 40, 2),
	goals = text(slot(0.96, 0.115, 0.5, 0.12, 0.5, 0), 40, 2), -- Goals.hud: next, then long
	surge = text(slot(0.96, 0.06, 0.5, 0.24, 0.5, 0), 40, 1),
	hint = slot(0.5, 0.07, 0.5, 0.305, 0.5, 0), -- where OnboardingHint draws at this top edge
	panel = text(slot(0.96, 0.495, 0.5, 0.305, 0.5, 0), 40, 1), -- the open menu panel's rows
	meter = slot(0.6, 0.04, 0.5, 0.85, 0.5, 1),
	row = row,
}
