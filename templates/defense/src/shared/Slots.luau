--!strict
-- Defense HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#729) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.
local Config = require("./Config")

local TOP_LEFT, BOTTOM = { 0, 0 }, { 0.5, 1 }
local function tap(x: number, y: number): any
	return { size = { 0.22, 0.09 }, pos = { x, y }, anchor = BOTTOM, tap = true }
end
local function text(w: number, h: number, x: number, y: number): any
	return { size = { w, h }, pos = { x, y }, anchor = TOP_LEFT }
end

local difficulty = tap(0.14, 0.86)
difficulty.step, difficulty.count = { 0.24, 0 }, #Config.difficulties

return {
	status = text(0.6, 0.07, 0.2, 0.02),
	goals = text(0.4, 0.08, 0.35, 0.1),
	toast = text(0.5, 0.05, 0.35, 0.19),
	-- The lobby is a panel now: it starts closed and opens from the menu column.
	lobby = text(0.3, 0.5, 0.17, 0.34),
	menu = {
		size = { 0.14, 0.07 },
		pos = { 0.01, 0.02 },
		anchor = TOP_LEFT,
		tap = true,
		step = { 0, 0.08 },
		count = 3 + (if #(Config.leaderboards or {}) > 0 then 1 else 0),
	},
	difficulty = difficulty,
	nextwave = tap(0.26, 0.97),
	unit = tap(0.74, 0.97),
	trade = tap(0.86, 0.86),
}
