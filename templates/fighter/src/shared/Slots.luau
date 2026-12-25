--!strict
-- Fighter HUD slots (device/Fit), placed by the client through Fit.apply and laid out on every
-- screen by the scorecard's Devices item. `text` is the longest line in characters and the
-- lines each holds at the 14 pt floor (tests/FighterHud checks spec names); buttons are 44+ pt.
-- Rows: rank, stats, goals, boss bar beside the banner, hint, then four rows of buttons.

local function slot(w: number, h: number, x: number, y: number, text: { number }): any
	return { size = { w, h }, pos = { x, y }, anchor = { 0, 0 }, text = text }
end
local function tap(w: number, h: number, x: number, y: number, text: { number }): any
	local s = slot(w, h, x, y, text)
	s.tap = true
	return s
end
local ROW, STEP = 0.142, 0.1425 -- a button row: 44 pt tall on an 844x390 phone
local function row(i: number): number
	return 0.43 + (i - 1) * STEP
end

local train = tap(0.24, ROW, 0, row(1), { 10, 1 })
train.step, train.count = { 0.25, 0 }, 4 -- the spec's four stats at most
local store = tap(0.3, ROW, 0, row(3), { 12, 2 })
store.step, store.count = { 0, STEP }, 2
local hotbar = tap(0.185, ROW, 0.43, row(3), { 7, 2 }) -- Hotbar 4-6; 1-3 sit below
hotbar.step, hotbar.count = { 0.19, 0 }, 3
local hotbarLow = table.clone(hotbar)
hotbarLow.pos = { 0.43, row(4) }
local event = slot(0.48, 0.12, 0.52, 0.246, { 21, 2 })
event.group = "banner" -- the duel line hides the event banner while it shows
local duel = table.clone(event)

return {
	header = slot(0.96, 0.06, 0.02, 0, { 42, 1 }),
	stats = slot(0.96, 0.06, 0.02, 0.062, { 42, 1 }),
	goals = slot(0.96, 0.12, 0.02, 0.124, { 42, 2 }),
	boss = slot(0.48, 0.06, 0.02, 0.246, { 21, 1 }),
	event = event,
	duelLine = duel,
	hint = slot(0.96, 0.06, 0.02, 0.368, { 42, 1 }),
	train = train,
	transform = tap(0.22, ROW, 0, row(2), { 9, 2 }),
	gear = tap(0.37, ROW, 0.23, row(2), { 16, 2 }), -- the next piece's name, then its cost
	ascend = tap(0.25, ROW, 0.61, row(2), { 9, 2 }),
	duel = tap(0.13, ROW, 0.87, row(2), { 1, 1 }),
	store = store,
	hotbar = hotbar,
	hotbarLow = hotbarLow,
	-- Overlays, not measured: the transformation title card and the power board panel, which
	-- the top-bar menu opens over the HUD like the framework's panels.
	card = { size = { 1, 0.3 }, pos = { 0, 0.35 }, anchor = { 0, 0 } },
	board = { size = { 0.6, 0.3 }, pos = { 0.2, 0.1 }, anchor = { 0, 0 } },
}
