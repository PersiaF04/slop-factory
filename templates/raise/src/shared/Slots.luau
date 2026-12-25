--!strict
-- Raise HUD slots (device/Fit, #733): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item lays
-- them out on every Fit screen. Each declares `text` (longest line in characters, lines), so
-- Fit measures it for clipping and overlap; tests/RaiseHud.spec.luau holds every committed
-- game's strings to those budgets. Buttons are 44+ pt tap targets, landscape phones included.

local function slot(w: number, h: number, x: number, y: number, ax: number, ay: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay } }
end
local function text(s: any, chars: number, lines: number): any
	s.text = { chars, lines }
	return s
end
-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number): any
	local s = slot(w, h, x, y, 0.5, 1)
	s.tap = true
	return s
end
local function stack(s: any, dx: number, dy: number, count: number): any
	s.step, s.count = { dx, dy }, count
	return s
end

-- The open panel (its menu is in the top bar), down the right: one `rows` entry per line.
local panel = text(slot(0.5, 0.46, 0.98, 0.3, 1, 0), 22, 3)
panel.rows = 3

return {
	header = text(slot(0.96, 0.06, 0.5, 0, 0.5, 0), 40, 1),
	growth = text(slot(0.96, 0.06, 0.5, 0.06, 0.5, 0), 40, 1),
	-- The next care action, the next form or the release, then the bonuses running.
	goals = text(slot(0.96, 0.17, 0.5, 0.12, 0.5, 0), 40, 3),
	-- One bar per care stat, down the left; specs keep to `count` stats.
	bars = text(stack(slot(0.3, 0.06, 0.02, 0.3, 0, 0), 0, 0.065, 3), 12, 1),
	-- The core loop: one care item per button along the bottom (name, cost, effect).
	items = text(stack(tap(0.32, 0.175, 0.17, 0.99), 0.33, 0, 3), 13, 3),
	-- First-minute hints (OnboardingHint) under the bars, clear of the release and the panel.
	hint = text(slot(0.44, 0.17, 0.02, 0.49, 0, 0), 19, 3),
	-- Shown once evolved, under the hint and clear of the panel.
	release = text(tap(0.44, 0.145, 0.24, 0.81), 19, 2),
	panel = panel,
}
