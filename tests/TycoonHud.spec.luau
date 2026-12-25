-- The tycoon HUD (#737): every element sits at a Slots.luau slot that fits every screen,
-- and the client keeps no UDim2 placement of its own (the scorecard's Devices item).
local fs = require("@lune/fs")
local Config = require("../templates/tycoon/src/shared/Config")
local Fit = require("../packages/framework/src/device/Fit")
local Placement = require("./device/Placement")
local Slots = require("../templates/tycoon/src/shared/Slots")

return function(t)
	t.test("HUD slots fit phone, tablet and console", function()
		t.expect(#Fit.audit(Slots) == 0, table.concat(Fit.audit(Slots), "; "))
		t.expect(
			Slots.menu.count == 2 + (if #(Config.leaderboards or {}) > 0 then 1 else 0),
			"menu: Daily, Settings, plus Boards when the game has leaderboards"
		)
	end)

	t.test("the client places every HUD element through a slot", function()
		local source = fs.readFile("templates/tycoon/src/client/init.client.luau")
		t.expect(#Placement.check(source) == 0, table.concat(Placement.check(source), "; "))
		for name in Slots do
			t.expect(
				string.find(source, `Slots.{name}`) ~= nil,
				`{name} is never applied in the client`
			)
		end
	end)
end
