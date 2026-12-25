--!strict
-- Rpg HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out on every Fit screen. Buttons are 44+ pt tap targets. Labels declare
-- `text` (longest line in characters, lines), so Fit fails them if they clip at the smallest
-- text size or overlap; a `group` shares one place, shown one at a time. Top down: the readout
-- and goal rail, the onboarding hint, the event banner or a toast; then rested XP and the drop
-- meter or combo on the left, the panel place on the right (its menu is in the top bar), and
-- the ability button under it, 44 pt tall even on a landscape phone. The bottom left stays
-- clear for the touch thumbstick.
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

-- On a landscape phone (311 safe px tall) a 14 pt line is 0.057 of the height, two lines
-- 0.113, and a 44 pt tap target 0.1415.
local LINE, TWO, TAP = 0.057, 0.113, 0.1415

return {
	status = slot(0.98, LINE, 0.01, 0, { 32 }),
	goals = stack(slot(0.98, LINE, 0.01, 0.062, { 44 }), 3, 0, 0.061), -- GoalRail.MAX_SLOTS
	-- OnboardingHint draws itself 0.5 wide and 0.07 tall, centred; the client passes its y.
	hint = { size = { 0.5, 0.07 }, pos = { 0.5, 0.246 }, anchor = { 0.5, 0 } },
	banner = group("notice", slot(0.98, TWO, 0.01, 0.321, { 44, 2 })),
	toast = group("notice", slot(0.98, TWO, 0.01, 0.321, { 44, 2 })),
	rested = slot(0.42, TWO, 0.01, 0.44, { 18, 2 }),
	pity = group("meter", slot(0.42, LINE, 0.01, 0.558, { 18 })),
	combo = group("meter", slot(0.42, LINE, 0.01, 0.558, { 18 })),
	-- Panels and the class picker scroll, with 44 pt rows.
	panel = group("panel", slot(0.55, 0.41, 0.44, 0.44, { 24 })),
	picker = group("panel", slot(0.55, 0.41, 0.44, 0.44, { 24 })),
	ability = tap(slot(0.55, TAP, 0.44, 1 - TAP)),
}
