--!strict
-- Simulator HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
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

-- A measured line (#722): Fit fails it when its 40 characters clip or it overlaps.
local function line(y: number): any
	local s = slot(0.9, 0.06, 0.5, y, 0.5, 0)
	s.text = { 40 }
	return s
end

local goals = slot(0.4, 0.045, 0.5, 0.1, 0.5, 0)
goals.step, goals.count = { 0, 0.05 }, 3 -- GoalRail.MAX_SLOTS

return {
	bar = slot(0.6, 0.07, 0.5, 0.02, 0.5, 0),
	goals = goals,
	hint = line(0.28), -- OnboardingHint
	notice = line(0.35), -- one at a time: reveal, rare pulls, spin, away, daily, Gust Hour
	session = slot(0.4, 0.2, 0.5, 0.45, 0.5, 0.5),
	combo = slot(0.24, 0.05, 0.5, 0.82, 0.5, 1),
	pets = slot(0.28, 0.5, 0.01, 0.12, 0, 0),
	board = slot(0.28, 0.5, 0.36, 0.12, 0, 0),
	odds = slot(0.28, 0.5, 0.71, 0.12, 0, 0),
	theirs = slot(0.28, 0.14, 0.36, 0.56, 0, 0),
	spinOdds = slot(0.16, 0.1, 0.1, 0.74, 0.5, 1),
	train = tap(0.3, 0.14, 0.5, 0.97),
	prevZone = tap(0.12, 0.1, 0.1, 0.97),
	nextZone = tap(0.12, 0.1, 0.9, 0.97),
	upgrade = tap(0.16, 0.09, 0.26, 0.97),
	sessionButton = tap(0.16, 0.09, 0.74, 0.97),
	egg = tap(0.2, 0.09, 0.26, 0.82),
	rebirth = tap(0.2, 0.09, 0.74, 0.82),
	spin = tap(0.12, 0.09, 0.1, 0.84),
	confirm = tap(0.12, 0.07, 0.43, 0.8),
	cancel = tap(0.12, 0.07, 0.57, 0.8),
	trade = tap(0.12, 0.07, 0.1, 0.1),
	top = tap(0.12, 0.07, 0.9, 0.1),
}
