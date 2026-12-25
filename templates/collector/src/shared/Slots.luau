--!strict
-- Collector HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#728) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.

local function slot(w: number, h: number, x: number, y: number, ax: number, ay: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay } }
end
-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number): any
	local s = slot(w, h, x, y, 0.5, 1)
	s.tap = true
	return s
end

local goals = slot(0.5, 0.035, 0.5, 0.09, 0.5, 0)
goals.step, goals.count = { 0, 0.035 }, 2

return {
	cash = slot(0.4, 0.07, 0.5, 0.02, 0.5, 0),
	goals = goals,
	away = slot(0.5, 0.035, 0.5, 0.165, 0.5, 0),
	event = slot(0.26, 0.04, 0.01, 0.025, 0, 0),
	toast = slot(0.5, 0.045, 0.5, 0.21, 0.5, 0),
	belt = slot(0.3, 0.45, 0.69, 0.12, 0, 0),
	mine = slot(0.28, 0.4, 0.01, 0.18, 0, 0),
	grab = slot(0.28, 0.3, 0.36, 0.17, 0, 0),
	trade = slot(0.5, 0.5, 0.5, 0.45, 0.5, 0.5),
	visitBar = slot(0.4, 0.07, 0.5, 0.86, 0.5, 1),
	bar = slot(0.9, 0.1, 0.5, 0.97, 0.5, 1),
}
