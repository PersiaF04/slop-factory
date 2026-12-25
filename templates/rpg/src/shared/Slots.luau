--!strict
-- Rpg HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out on every Fit screen. Buttons are 44+ pt tap targets. Top down: the
-- readout and goal rail, the onboarding hint, the event banner and toasts; then rested XP
-- beside the panel area (one panel at a time, so panels share a group; their menu is in the
-- top bar), the drop meter and combo, and the ability button on the right of the thumb zone.

local function slot(w: number, h: number, x: number, y: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { 0, 0 } }
end
local function stack(s: any, count: number, dx: number, dy: number): any
	s.count, s.step = count, { dx, dy }
	return s
end
local function tap(s: any): any
	s.tap = true
	return s
end
local function panel(s: any): any
	s.group = "panel"
	return s
end

return {
	status = slot(0.98, 0.055, 0.01, 0),
	goals = stack(slot(0.98, 0.038, 0.01, 0.065), 3, 0, 0.042), -- GoalRail.MAX_SLOTS
	-- OnboardingHint draws itself 0.5 wide and 0.07 tall, centred; the client passes its y.
	hint = { size = { 0.5, 0.07 }, pos = { 0.5, 0.195 }, anchor = { 0.5, 0 } },
	banner = slot(0.98, 0.035, 0.01, 0.27),
	toast = slot(0.98, 0.055, 0.01, 0.31),
	rested = slot(0.32, 0.04, 0.01, 0.375),
	panel = panel(slot(0.64, 0.325, 0.35, 0.375)),
	picker = panel(slot(0.64, 0.325, 0.35, 0.375)),
	pity = slot(0.32, 0.035, 0.35, 0.75),
	combo = slot(0.31, 0.035, 0.68, 0.75),
	ability = tap(slot(0.3, 0.205, 0.69, 0.79)),
}
