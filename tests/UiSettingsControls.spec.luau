-- SettingsControls (#1567): the Settings card's action row — a Selectable tap fires
-- its callback; nothing is saved. Runs under the Lune roblox fake.
local roblox = require("@lune/roblox")
local SettingsControls = require("../templates/simulator/src/client/ui/SettingsControls")

local wired: { { node: any, event: string, fn: (...any) -> () } } = {}
local function fire(node: any, event: string)
	for _, w in wired do
		if w.node == node and w.event == event then
			w.fn()
		end
	end
end

local function env()
	return {
		rbx = roblox,
		theme = require("../templates/simulator/src/shared/Theme"),
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}
end

return function(t)
	t.test("action fires its callback once per tap", function()
		local presses = 0
		local button = SettingsControls.action(env(), {
			parent = roblox.Instance.new("Frame"),
			order = 5,
			key = "resetCamera",
			label = "Reset camera",
			onPress = function()
				presses += 1
			end,
		})
		t.expect(button ~= nil and button.Text == "Reset camera", "the action button")
		fire(button, "Activated")
		fire(button, "Activated")
		t.expect(presses == 2, "two taps, two resets")
	end)

	t.test("the row is Selectable and 44 pt tall for pads and touch", function()
		local button = SettingsControls.action(env(), {
			parent = roblox.Instance.new("Frame"),
			order = 5,
			key = "resetCamera",
			label = "Reset camera",
			onPress = function() end,
		})
		t.expect(button.Selectable and button.Size.Y.Offset == 44, "pad-ready touch target")
	end)
end
