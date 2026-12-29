--!strict
-- Grow HUD slots (device/Fit): the Scale size, position and anchor of every on-screen
-- element. The client places each through Fit.apply, and the scorecard's Devices item
-- (#295) lays them out at phone, tablet and console. Buttons are 44+ pt tap targets.
local Config = require("./Config")

local TOP_LEFT = { 0, 0 }
local function text(w: number, h: number, x: number, y: number): any
	return { size = { w, h }, pos = { x, y }, anchor = TOP_LEFT }
end
local function tap(x: number, y: number, count: number?): any
	local slot = text(0.17, 0.15, x, y)
	slot.tap, slot.count = true, count
	slot.step = if count then { 0, 0.16 } else nil
	return slot
end

return {
	coins = text(0.4, 0.06, 0.3, 0.02),
	status = text(0.5, 0.04, 0.25, 0.09),
	goals = text(0.5, 0.08, 0.25, 0.14),
	grid = text(0.62, 0.3, 0.19, 0.68),
	index = text(0.5, 0.4, 0.25, 0.24),
	pity = text(0.17, 0.05, 0.02, 0.6),
	toast = text(0.5, 0.06, 0.25, 0.6),
	seeds = (function()
		local row = tap(0.02, 0.84, #Config.seeds)
		row.step = { 0.16, 0 } -- a hotbar row along the garden's foot, not a rail
		return row
	end)(),
	expand = tap(0.81, 0.34),
	indexButton = tap(0.02, 0.04),
	visit = tap(0.81, 0.02),
	home = tap(0.81, 0.18),
	trade = tap(0.82, 0.84), -- the hotbar's sixth tile
	store = tap(0.81, 0.5, #Config.monetization.passes + #Config.monetization.products),
}
