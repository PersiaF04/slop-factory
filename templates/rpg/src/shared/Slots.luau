--!strict
-- Rpg HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out on every Fit screen. Buttons are 44+ pt tap targets. Labels declare
-- `text` (longest line in characters, lines), so Fit fails them if they clip at the smallest
-- text size or overlap; a `group` shares one place, shown one at a time. Top down: the readout
-- and goal rail, the onboarding hint, the event banner or a toast; then rested XP and the stat
-- buttons on the left, and on the right the points, the panel place, the drop meter or combo
-- and the ability button; then two rows of menu and store buttons in the thumb zone.
local function slot(w: number, h: number, x: number, y: number, text: { number }?): any
	return { size = { w, h }, pos = { x, y }, anchor = { 0, 0 }, text = text }
end
local function stack(s: any, count: number, dx: number, dy: number): any
	s.count, s.step = count, { dx, dy }
	return s
end
local function tap(s: any): any
	s.tap = true
	return s
end
local function group(name: string, s: any): any
	s.group = name
	return s
end

-- A line at 14 pt fills 0.057 of a landscape phone's height; LINE is that, TWO two lines.
local LINE, TWO = 0.057, 0.113
local ROW = 6 -- buttons per thumb-zone row: the menu, then the store

return {
	status = slot(0.98, LINE, 0.01, 0, { 32 }),
	goals = stack(slot(0.98, LINE, 0.01, 0.062, { 44 }), 3, 0, 0.061), -- GoalRail.MAX_SLOTS
	-- OnboardingHint draws itself 0.5 wide and 0.07 tall, centred; the client passes its y.
	hint = { size = { 0.5, 0.07 }, pos = { 0.5, 0.246 }, anchor = { 0.5, 0 } },
	banner = group("notice", slot(0.98, TWO, 0.01, 0.321, { 44, 2 })),
	toast = group("notice", slot(0.98, TWO, 0.01, 0.321, { 44, 2 })),
	rested = slot(0.42, TWO, 0.01, 0.439, { 18, 2 }),
	stats = tap(stack(slot(0.42, 0.067, 0.01, 0.557), 4, 0, 0.068)), -- Rules.STATS
	points = slot(0.55, LINE, 0.44, 0.439, { 15 }),
	panel = group("panel", slot(0.55, 0.155, 0.44, 0.501, { 24 })),
	picker = group("panel", slot(0.55, 0.155, 0.44, 0.501, { 24 })),
	pity = group("meter", slot(0.55, LINE, 0.44, 0.661, { 18 })),
	combo = group("meter", slot(0.55, LINE, 0.44, 0.661, { 18 })),
	ability = tap(slot(0.55, 0.132, 0.44, 0.723)),
	menu = tap(stack(slot(0.155, 0.067, 0.01, 0.86), ROW, 0.165, 0)),
	more = tap(stack(slot(0.155, 0.067, 0.01, 0.928), ROW, 0.165, 0)),
}
