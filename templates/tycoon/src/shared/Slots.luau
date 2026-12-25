--!strict
-- Tycoon HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.
local Config = require("./Config")

local BUTTON, TOP_LEFT = { 0.24, 0.08 }, { 0, 0 }
local function tap(x: number, y: number, count: number?): any
	local step = if count then { 0, -0.09 } else nil
	return {
		size = BUTTON,
		pos = { x, y },
		anchor = TOP_LEFT,
		tap = true,
		step = step,
		count = count,
	}
end
local function text(w: number, h: number, x: number, y: number): any
	return { size = { w, h }, pos = { x, y }, anchor = TOP_LEFT }
end

local goals = text(0.26, 0.05, 0.72, 0.02)
goals.step, goals.count = { 0, 0.06 }, 2

return {
	cash = text(0.4, 0.07, 0.3, 0.02),
	pending = text(0.3, 0.05, 0.35, 0.1),
	goals = goals,
	streak = text(0.26, 0.05, 0.02, 0.02),
	event = text(0.26, 0.04, 0.02, 0.08),
	social = text(0.22, 0.04, 0.02, 0.13),
	away = text(0.5, 0.06, 0.25, 0.24),
	session = text(0.4, 0.2, 0.3, 0.32),
	menu = {
		size = { 0.14, 0.07 },
		pos = { 0.01, 0.18 },
		anchor = TOP_LEFT,
		tap = true,
		step = { 0, 0.08 },
		count = 2 + (if #(Config.leaderboards or {}) > 0 then 1 else 0),
	},
	rebirth = tap(0.74, 0.88),
	passes = tap(0.02, 0.88, #Config.monetization.passes),
	products = tap(0.74, 0.79, #Config.monetization.products),
	visit = tap(0.38, 0.88),
	visitSetting = tap(0.38, 0.79),
	sessionButton = tap(0.38, 0.7),
}
