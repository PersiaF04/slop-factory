--!strict
-- Simulator HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone portrait and landscape, tablet, laptop and console. Every slot
-- declares its longest line (`text`: characters, lines), so Fit fails CI when one clips or
-- overlaps another (#722). On join only the core loop shows: the bar, the goal rail and Train;
-- the four menus live in the top bar, and every menu panel opens one at a time in `panel`.

local function slot(w: number, h: number, x: number, y: number, chars: number): any
	return { size = { w, h }, pos = { x, y }, anchor = { 0.5, 0 }, text = { chars } }
end

local goals = slot(0.9, 0.06, 0.5, 0.08, 40) -- "Session: Rebirth at 132.2K Breeze: x2.5"
goals.step, goals.count = { 0, 0.065 }, 3 -- GoalRail.MAX_SLOTS

-- Buttons hang from their bottom centre, as the thumb-zone row does.
local train = slot(0.36, 0.16, 0.5, 1, 5)
train.anchor, train.tap = { 0.5, 1 }, true
local combo = slot(0.28, 0.08, 0.84, 1, 9) -- "Combo x25", beside Train
combo.anchor = { 0.5, 1 }

return {
	bar = slot(0.9, 0.07, 0.5, 0, 24), -- "Breeze 1.3K   Gems 12"
	goals = goals,
	hint = slot(0.9, 0.06, 0.5, 0.28, 40), -- OnboardingHint
	notice = slot(0.9, 0.06, 0.5, 0.35, 40), -- one at a time: reveal, away, Gust Hour
	panel = slot(0.9, 0.4, 0.5, 0.42, 30), -- the open menu panel; its rows are 44 pt
	train = train,
	combo = combo,
}
