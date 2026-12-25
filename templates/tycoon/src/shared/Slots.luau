--!strict
-- Tycoon HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at every screen. Buttons are 44+ pt tap targets; `text` slots are
-- measured (longest line, lines) so the layout check can see clipping (#746).
local Config = require("./Config")

local BUTTON, TOP_LEFT = { 0.24, 0.15 }, { 0, 0 }
local function tap(x: number, y: number, count: number?): any
	return {
		size = BUTTON,
		pos = { x, y },
		anchor = TOP_LEFT,
		tap = true,
		step = if count then { 0, -0.16 } else nil,
		count = count,
	}
end
local function text(w: number, h: number, x: number, y: number, chars: number): any
	return { size = { w, h }, pos = { x, y }, anchor = TOP_LEFT, text = { chars, 1 } }
end

local goals = text(0.75, 0.06, 0.02, 0.37, 28)
goals.step, goals.count = { 0, 0.06 }, 2

return {
	streak = text(0.75, 0.06, 0.02, 0.02, 28),
	event = text(0.75, 0.06, 0.02, 0.08, 20),
	social = text(0.75, 0.06, 0.02, 0.14, 25),
	cash = text(0.5, 0.09, 0.25, 0.21, 15),
	pending = text(0.5, 0.06, 0.25, 0.3, 16),
	goals = goals,
	away = text(0.72, 0.06, 0.02, 0.5, 32),
	-- The session summary is a panel: closed until its button opens it, so unmeasured.
	session = { size = { 0.75, 0.4 }, pos = { 0.2, 0.3 }, anchor = TOP_LEFT },
	menu = {
		size = { 0.2, 0.15 },
		pos = { 0.78, 0.02 },
		anchor = TOP_LEFT,
		tap = true,
		step = { 0, 0.15 },
		count = 2 + (if #(Config.leaderboards or {}) > 0 then 1 else 0),
	},
	rebirth = tap(0.74, 0.85),
	passes = tap(0.02, 0.85, #Config.monetization.passes),
	products = tap(0.74, 0.69, #Config.monetization.products),
	visit = tap(0.38, 0.85),
	visitSetting = tap(0.38, 0.69),
	sessionButton = tap(0.38, 0.53),
}
