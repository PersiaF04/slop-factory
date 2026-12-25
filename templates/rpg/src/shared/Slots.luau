--!strict
-- Rpg HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out on every Fit screen. Buttons are 44+ pt tap targets. Top down: the
-- readout and goal rail, the onboarding hint, the event banner and toasts; then the
-- stat column beside the panel area (one panel at a time, so panels share a group); then
-- the menu and store rows in the thumb zone with the ability button on the right.
local Config = require("./Config")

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

local MENU = 4 -- buttons per menu row (Party, Bag, Index, Session / Odds, Daily, Settings, Ranks)

return {
	status = slot(0.98, 0.055, 0.01, 0),
	goals = stack(slot(0.98, 0.038, 0.01, 0.065), 3, 0, 0.042), -- GoalRail.MAX_SLOTS
	-- OnboardingHint draws itself 0.5 wide and 0.07 tall, centred; the client passes its y.
	hint = { size = { 0.5, 0.07 }, pos = { 0.5, 0.195 }, anchor = { 0.5, 0 } },
	banner = slot(0.98, 0.035, 0.01, 0.27),
	toast = slot(0.98, 0.055, 0.01, 0.31),
	rested = slot(0.32, 0.04, 0.01, 0.375),
	points = slot(0.32, 0.04, 0.01, 0.42),
	stats = tap(stack(slot(0.32, 0.067, 0.01, 0.47), 4, 0, 0.07)), -- Rules.STATS
	panel = panel(slot(0.64, 0.325, 0.35, 0.375)),
	picker = panel(slot(0.64, 0.325, 0.35, 0.375)),
	pity = slot(0.32, 0.035, 0.35, 0.75),
	combo = slot(0.31, 0.035, 0.68, 0.75),
	menu = tap(stack(slot(0.16, 0.067, 0.01, 0.79), MENU, 0.17, 0)),
	more = tap(stack(slot(0.16, 0.067, 0.01, 0.86), MENU, 0.17, 0)),
	store = tap(
		stack(
			slot(0.16, 0.067, 0.01, 0.93),
			#Config.monetization.passes + #Config.monetization.products,
			0.17,
			0
		)
	),
	ability = tap(slot(0.3, 0.205, 0.69, 0.79)),
}
