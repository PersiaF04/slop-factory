-- The plain Journey bar's tap target (#1562, Devin review of #1626): the bar is shorter than
-- 44 px on a 390 px landscape phone, so its button is centred on it with a 44 x 44 minimum,
-- and that grown target stays clear of the goal line under it.
local fs = require("@lune/fs")
local Slots = require("../templates/simulator/src/shared/Slots")

local PHONE_H = 390 -- a landscape phone's height in px

return function(t)
	t.test("the Journey bar alone is under 44 px on a landscape phone", function()
		local bar = (Slots :: any).journey
		t.expect(bar.size[2] * PHONE_H < 44, "the bar needs a grown tap target")
	end)

	t.test("journeyTap is centred on the bar with a 44 x 44 minimum", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local at = init:find('local journeyTap = make("TextButton"', 1, true)
		t.expect(at ~= nil, "journeyTap exists")
		local stop = init:find("journeyTap.Activated:Connect", at, true)
		t.expect(stop ~= nil, "journeyTap opens Journey")
		local block = init:sub(at :: number, stop :: number)
		t.expect(
			block:find("AnchorPoint = Vector2.new(0.5, 0.5)", 1, true) ~= nil,
			"centred anchor"
		)
		t.expect(block:find("Position = UDim2.fromScale(0.5, 0.5)", 1, true) ~= nil, "centred")
		local min = 'make("UISizeConstraint", { MinSize = Vector2.new(44, 44) }, journeyTap)'
		t.expect(block:find(min, 1, true) ~= nil, "44 x 44 minimum")
	end)

	t.test("the grown target stays above the goal line", function()
		local bar, goals = (Slots :: any).journey, (Slots :: any).goals
		local centre = (bar.pos[2] + bar.size[2] / 2) * PHONE_H
		t.expect(centre + 22 < goals.pos[2] * PHONE_H, "clear of the goals slot")
	end)
end
