-- KiteButton (#1136): a paper kite whose art squashes and lifts while its 44 pt hit area stays.
local FakeUi = require("./FakeUi")
local KiteButton = require("../templates/simulator/src/client/ui/KiteButton")
local Theme = require("../templates/simulator/src/shared/Theme")
local KiteSail = require("../templates/simulator/src/shared/KiteSail")
local roblox = require("@lune/roblox")
local Color3 = roblox.Color3

local function rig()
	local rbx, made = FakeUi.world()
	rbx.ColorSequenceKeypoint = roblox.ColorSequenceKeypoint
	local log = { pressed = {}, taps = 0, unpressed = 0 }
	local motion = {
		press = function(button: any, visual: any)
			log.pressed = { button, visual }
			return function()
				log.unpressed += 1
			end
		end,
	}
	local function sway(_: string, t: number, wind: number): number
		return t * wind
	end
	local deps =
		{ rbx = rbx, motion = motion, theme = Theme, sail = KiteSail, sway = sway, minText = 14 }
	local k = KiteButton.new(deps, {
		name = "Shop",
		text = "Shop",
		onTap = function()
			log.taps += 1
		end,
	})
	return k, log, made
end

-- Whether the sail's gradient stop `i` (1 the top, lifted toward paper; 2 its own colour) is `hex`.
local function stop(k: any, i: number, hex: string): boolean
	local c, want =
		k.kite:FindFirstChildOfClass("UIGradient").Color.Keypoints[i].Value, Color3.fromHex(hex)
	return math.abs(c.R - want.R) + math.abs(c.G - want.G) + math.abs(c.B - want.B) < 1e-3
end

return function(t)
	t.test("the art squashes, the 44 pt hit area stays, a tap reaches its handler", function()
		local k, log, made = rig()
		t.expect(log.pressed[1] == k.button and log.pressed[2] == k.art, "press drives the art")
		t.expect(k.art.Parent == k.wrap and k.kite.Parent == k.art and k.label.Parent == k.art)
		t.expect(k.button.Text == "" and k.label.Text == "Shop", "the label lives in the art")
		local floor = FakeUi.all(made, "UISizeConstraint")[1]
		t.expect(floor.Parent == k.button and floor.MinSize.X >= 44 and floor.MinSize.Y >= 44)
		t.expect(k.button.Selectable and k.button.ZIndex == 3, "gamepad-selectable, over the art")
		local text = FakeUi.all(made, "UITextSizeConstraint")[1]
		t.expect(text.Parent == k.label and text.MinTextSize >= 14, "text never under 14")
		k.button.Activated:Fire()
		t.expect(log.taps == 1)
		k.flutter(2, 0.5)
		t.expect(k.kite.Rotation == 46, "flutter swings the diamond on its string")
		k.destroy()
		t.expect(log.unpressed == 1 and k.wrap.destroyed, "destroy disconnects")
	end)

	t.test("paint sets the sail's colour, its top lifted toward paper", function()
		local k = rig()
		k.paint("#ff0000")
		t.expect(stop(k, 2, "#ff0000"), "the sail's own colour")
		t.expect(stop(k, 1, Theme.mix("#ff0000", Theme.base.paper, KiteButton.LIFT)), "lifted top")
	end)

	t.test("disabled: greyed sail, dashed rim built once, faded label, no taps", function()
		local k, log, made = rig()
		k.paint("#ff0000")
		local rim = k.kite:FindFirstChildOfClass("UIStroke")
		k.setEnabled(false)
		local c = k.kite:FindFirstChildOfClass("UIGradient").Color.Keypoints[2].Value
		t.expect(math.abs(c.R - c.G) < 0.25 and c.R < 1, "the hue drains")
		t.expect(not rim.Enabled and not k.button.Interactable and not k.button.Selectable)
		t.expect(k.label.TextTransparency == KiteSail.FADE, "a faded label")
		local frames, shown = FakeUi.all(made, "Frame"), 0
		for _, f in frames do
			shown += if f.Name == "Dash" and f.Visible ~= false then 1 else 0
		end
		t.expect(shown == KiteSail.DASHES * 4, "the dashed rim")
		k.button.Activated:Fire()
		k.setEnabled(false)
		t.expect(log.taps == 0 and #FakeUi.all(made, "Frame") == #frames, "no taps; built once")
		k.setEnabled(true)
		t.expect(stop(k, 2, "#ff0000") and rim.Enabled and k.button.Interactable, "restored")
		k.button.Activated:Fire()
		t.expect(log.taps == 1)
	end)
end
