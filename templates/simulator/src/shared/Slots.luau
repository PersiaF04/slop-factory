--!strict
-- Simulator HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.
-- The middle of the screen stays clear for the character: balances sit top-left, menus in a
-- left column, the one goal and the big Train button along the bottom (#778).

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
local function line(w: number, y: number): any
	local s = slot(w, 0.05, 0.5, y, 0.5, 0)
	s.text = { 40 }
	return s
end

-- The open menu card, centred; the client caps its width so it never spans a wide screen.
local panel = slot(0.92, 0.8, 0.5, 0.5, 0.5, 0.5)
panel.text = { 30 }

-- One goal, right above Train: the next thing to do, nothing more.
local goals = slot(0.4, 0.045, 0.5, 0.8, 0.5, 1)
goals.step, goals.count = { 0, -0.05 }, 1

-- The left menu column, top to bottom.
local function menu(i: number): any
	return tap(0.15, 0.08, 0.095, 0.27 + i * 0.12) -- a clear gap between buttons
end

return {
	bar = slot(0.4, 0.06, 0.02, 0.02, 0, 0), -- balance pills, top-left
	journey = slot(0.3, 0.05, 0.7, 0.03, 0.5, 0), -- progress to the next zone
	level = slot(0.22, 0.045, 0.02, 0.1, 0, 0), -- kite level and progress to the next one
	unlock = slot(0.5, 0.15, 0.5, 0.3, 0.5, 0.5), -- the zone-unlocked pop-up
	notice = line(0.5, 0.1), -- one at a time: reveal, rare pulls, spin, away, daily, Gust Hour
	hint = line(0.6, 0.17), -- OnboardingHint
	goals = goals,
	panel = panel, -- the open menu card; its rows are 44 pt
	session = slot(0.9, 0.4, 0.5, 0.5, 0.5, 0.5),
	combo = slot(0.24, 0.04, 0.5, 0.735, 0.5, 1),
	shopButton = menu(1),
	perksButton = menu(5),
	rebirthButton = tap(0.15, 0.08, 0.905, 0.33), -- right side, under Settings
	petsButton = menu(2),
	sessionButton = menu(3),
	spin = menu(4),
	spinOdds = slot(0.2, 0.12, 0.17, 0.72, 0, 1),
	train = tap(0.3, 0.13, 0.5, 0.97),
}
