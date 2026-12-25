--!strict
-- Obby HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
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

local pass = slot(0.22, 0.07, 0.02, 0.86, 0, 1) -- left column, anchored bottom-left
pass.step, pass.count, pass.tap = { 0, -0.08 }, 2, true -- Config.monetization.passes

return {
	stage = slot(0.5, 0.07, 0.5, 0.02, 0.5, 0),
	goal = slot(0.5, 0.05, 0.5, 0.1, 0.5, 0),
	longGoal = slot(0.5, 0.04, 0.5, 0.16, 0.5, 0),
	banner = slot(0.6, 0.1, 0.5, 0.3, 0.5, 0),
	board = slot(0.26, 0.3, 0.98, 0.12, 1, 0),
	tokens = slot(0.06, 0.05, 0.99, 0.83, 1, 0),
	stamina = slot(0.2, 0.012, 0.4, 0.966, 0, 0.5), -- drains right-to-left from a fixed edge
	skip = tap(0.3, 0.09, 0.83, 0.95),
	pass = pass,
}
