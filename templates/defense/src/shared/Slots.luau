--!strict
-- Defense HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#729) lays them out at every screen. Buttons are 44+ pt tap targets; `text` slots are
-- measured (longest line, lines) so the layout check can see clipping (#746).
local Config = require("./Config")

local TOP_LEFT = { 0, 0 }
local function slot(w: number, h: number, x: number, y: number): any
	return { size = { w, h }, pos = { x, y }, anchor = TOP_LEFT }
end
local function tap(x: number, y: number): any
	local s = slot(0.22, 0.15, x, y)
	s.anchor, s.tap = { 0.5, 1 }, true
	return s
end
local function text(w: number, h: number, x: number, y: number, chars: number, lines: number): any
	local s = slot(w, h, x, y)
	s.text = { chars, lines }
	return s
end

local difficulty = tap(0.14, 0.86)
difficulty.step, difficulty.count = { 0.24, 0 }, #Config.difficulties

local goals = text(0.95, 0.29, 0.02, 0.09, 41, 5)
goals.group = "top" -- the toast overlays the goals band while it shows
local toast = text(0.95, 0.06, 0.02, 0.32, 41, 1)
toast.group = "top"

local boards = (Config :: any).leaderboards or {}
local menu = slot(0.2, 0.15, 0.78, 0.4)
menu.tap, menu.step = true, { 0, 0.15 }
menu.count = 3 + (if #boards > 0 then 1 else 0)

return {
	-- Wave / lives line, then the goals block (short + long + streak + away + event lines).
	status = text(0.6, 0.06, 0.2, 0.02, 26, 1),
	goals = goals,
	toast = toast,
	-- The lobby is a panel now: it starts closed and opens from the menu column.
	lobby = slot(0.61, 0.5, 0.02, 0.47),
	menu = menu,
	difficulty = difficulty,
	nextwave = tap(0.26, 0.97),
	unit = tap(0.74, 0.97),
	trade = tap(0.86, 0.86),
}
