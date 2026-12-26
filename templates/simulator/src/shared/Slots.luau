--!strict
-- Simulator HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone portrait and landscape, tablet, laptop and console. Every slot
-- declares its longest line (`text`: characters, lines), so Fit fails CI when one clips or
-- overlaps another (#722). The middle stays clear for the character (#778): balances and
-- progress along the top, one full-width goal line, four menus in a left column, Rebirth on
-- the right, and Train at the bottom. Open cards and pop-ups are overlays drawn on top.

local function slot(
	w: number,
	h: number,
	x: number,
	y: number,
	ax: number,
	ay: number,
	chars: number
): any
	return { size = { w, h }, pos = { x, y }, anchor = { ax, ay }, text = { chars } }
end

-- Buttons hang from their bottom centre, as the thumb-zone row does.
local function tap(w: number, h: number, x: number, y: number, chars: number): any
	local s = slot(w, h, x, y, 0.5, 1, chars)
	s.tap = true
	return s
end

-- A full-width measured line (#722): Fit fails it when its 40 characters clip or overlap.
local function line(y: number): any
	return slot(0.9, 0.06, 0.5, y, 0.5, 0, 40)
end

-- The left menu column, top to bottom: 44 pt tall even on a landscape phone.
local function menu(i: number): any
	return tap(0.2, 0.145, 0.12, 0.49 + (i - 1) * 0.16, 8) -- "Critters"
end

-- The goal line: one goal, the next thing to do (GoalRail shows the first of its slots).
local goals = slot(0.6, 0.06, 0.5, 0.284, 0.5, 0, 26) -- "Buy Bigger Kite Lv 16"; the fill shows progress
goals.step, goals.count = { 0, 0.065 }, 1

-- The open menu card and the zone pop-up draw over the HUD and share the front.
local panel = slot(0.92, 0.8, 0.5, 0.52, 0.5, 0.5, 30)
panel.overlay, panel.group = true, "front"
local unlock = slot(0.6, 0.15, 0.5, 0.3, 0.5, 0.5, 20) -- "Windy Cliffs x2"
unlock.overlay, unlock.group = true, "front"
-- Breeze Rush (#846): the live top-3 + own-rank card while a round runs, and the winner
-- pop-up at its end; both draw over the HUD in the same front group.
local rushBoard = slot(0.56, 0.24, 0.5, 0.44, 0.5, 0, 24) -- "3. Playername12345678 999.9K"
rushBoard.text[2], rushBoard.overlay, rushBoard.group = 4, true, "front"
-- The winner toast is a slim strip under the notice line (#973): at most 0.6 wide and off
-- the character, two lines at most. Bottom-anchored at the middle-third line: 0.113 is the
-- landscape two-line floor (2 x 1.25 x 14 in a 311 px safe height).
local rushWon = slot(0.6, 0.113, 0.5, 0.333, 0.5, 1, 26)
rushWon.text[2], rushWon.overlay, rushWon.group = 2, true, "front"
-- Kite Race (#888): a live place + progress pill while a round runs, and the podium pop-up
-- at the finish; the pill sits under the AFK banner's line, the card joins the front group.
local raceLine = slot(0.56, 0.06, 0.5, 0.7, 0.5, 0, 24) -- "#2 of 5 · 640/1500"
local raceWon = slot(0.6, 0.113, 0.5, 0.333, 0.5, 1, 26) -- same band: one toast at a time
-- Tangle duels (#852 G): the swinging-marker bar both tangled players tap, over the HUD.
local tangleBar = slot(0.6, 0.12, 0.5, 0.5, 0.5, 0.5, 22) -- "Tap when it's centred!"
tangleBar.overlay, tangleBar.group = true, "front"
raceWon.text[2], raceWon.overlay, raceWon.group = 2, true, "front"

return {
	bar = slot(0.45, 0.06, 0.02, 0.09, 0, 0, 18), -- "1.2K Breeze 12 Gems"
	journey = slot(0.4, 0.06, 0.78, 0.02, 0.5, 0, 17), -- "Windy Cliffs 72%"
	level = slot(0.45, 0.06, 0.02, 0.02, 0, 0, 12), -- "Lv 12 ★3 45%": on top, as wide as the bar
	-- One at a time: reveal, rare pulls, spin, away, daily, Gust Hour. A short pill, not a
	-- full-width bar, so it leaves the middle of the screen to the character.
	notice = slot(0.6, 0.06, 0.5, 0.16, 0.5, 0, 26),
	hint = line(0.222), -- OnboardingHint
	-- The AFK Cloud banner (#888): while the server flags OnAfk, a centred pill under the
	-- goal line counts down to the next gift and shows the banked pot — narrower than a
	-- line, so it clears the side button columns.
	afkBanner = slot(0.5, 0.06, 0.5, 0.36, 0.5, 0, 22), -- "AFK +1.2K · gift 14:59"
	goals = goals,
	shopButton = menu(1),
	petsButton = menu(2),
	sessionButton = menu(3),
	perksButton = menu(4),
	rebirthButton = tap(0.2, 0.145, 0.89, 0.49, 8),
	-- The quests card's opener: Rebirth's column keeps the left column at four (#849).
	presentButton = tap(0.2, 0.145, 0.89, 0.65, 8), -- "🎁 Quests"
	-- The Sky Journey card's opener (#852 lane E): third in Rebirth's column, still clear of
	-- the combo pill beside Train.
	journeyButton = tap(0.2, 0.145, 0.89, 0.81, 8), -- "🪁 Journey"
	panel = panel,
	unlock = unlock,
	rushBoard = rushBoard,
	rushWon = rushWon,
	raceLine = raceLine,
	raceWon = raceWon,
	tangleBar = tangleBar,
	train = tap(0.26, 0.16, 0.5, 1, 5),
	combo = slot(0.28, 0.08, 0.84, 1, 0.5, 1, 9), -- "Combo x25", beside Train
}
