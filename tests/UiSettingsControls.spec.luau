-- SettingsControls (#1567): the Settings card's toggle and action rows — a Selectable
-- tap sends the intent; the pill only flips when the synced setting comes back.
-- Runs under the Lune roblox fake.
local roblox = require("@lune/roblox")
local SettingsControls = require("../templates/simulator/src/client/ui/SettingsControls")
local Theme = require("../templates/simulator/src/shared/Theme")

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
		theme = Theme,
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}
end

local function toggle(sent: { any })
	return SettingsControls.toggle(env(), {
		parent = roblox.Instance.new("Frame"),
		order = 3,
		key = "hideKites",
		label = "Hide other kites",
		words = { on = "On", off = "Off" },
		send = function(key: string, value: boolean)
			table.insert(sent, { key = key, value = value })
		end,
	})
end

return function(t)
	t.test("a tap sends the opposite of the shown state; the pill flips only on apply", function()
		local sent = {}
		local g = toggle(sent)
		fire(g.row, "Activated")
		t.expect(#sent == 1 and sent[1].key == "hideKites" and sent[1].value == true, "on intent")
		local pill = g.row:FindFirstChild("Pill") :: any
		t.expect(pill.Text == "Off", "pill waits for the sync echo")
		g.show(true)
		t.expect(pill.Text == "On", "apply flips the pill")
		fire(g.row, "Activated")
		t.expect(sent[2].value == false, "second tap sends off")
	end)

	t.test("on and off paint with the buy and close tokens", function()
		local g = toggle({})
		local pill = g.row:FindFirstChild("Pill") :: any
		t.expect(
			pill.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.close),
			"off is close-red"
		)
		g.show(true)
		t.expect(pill.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.buy), "on is buy-green")
	end)

	t.test("the row is Selectable and 44 pt tall for pads and touch", function()
		local g = toggle({})
		t.expect(g.row.Selectable and g.row.Size.Y.Offset == 44, "pad-ready touch target")
	end)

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
end
