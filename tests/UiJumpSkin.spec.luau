-- JumpSkin (#1199): Roblox's touch jump button in paper. The stock art hides under the jump
-- medallion, a touch sinks it and the release springs it back, a mouse never does, one skin
-- per button, and a button the PlayerModule builds later is dressed too.
local FakeUi = require("./FakeUi")
local JumpSkin = require("../templates/simulator/src/client/ui/JumpSkin")
local ThumbPad = require("../templates/simulator/src/shared/ThumbPad")
local Theme = require("../templates/simulator/src/shared/Theme")
local Icons = require("../templates/simulator/src/shared/Icons")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")

local function rig()
	local rbx, made, instance = FakeUi.world()
	local log = { tweens = {} }
	local motion = {
		enabled = function()
			return false
		end,
		tween = function(inst: any, name: string, goal: any)
			table.insert(log.tweens, name)
			for k, v in goal do
				inst[k] = v
			end
		end,
		scale = function() end,
	}
	local root = instance("PlayerGui")
	root.DescendantAdded = FakeUi.signal()
	local deps = {
		rbx = rbx,
		motion = motion,
		theme = Theme,
		icons = Icons,
		iconArt = IconArt,
		pad = ThumbPad,
		root = root,
	}
	-- The PlayerModule's TouchGui/TouchControlFrame/JumpButton chain.
	local function build(): any
		local touchGui = instance("ScreenGui")
		touchGui.Name, touchGui.Parent = "TouchGui", root
		local frame = instance("Frame")
		frame.Name, frame.Parent = "TouchControlFrame", touchGui
		local button = instance("ImageButton")
		button.Name, button.Parent, button.ImageTransparency = "JumpButton", frame, 0
		button.InputBegan, button.InputEnded = FakeUi.signal(), FakeUi.signal()
		return button
	end
	return deps, log, made, build
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6 -- UDim2 holds float32
end

local function touch(rbx: any): any
	return { UserInputType = rbx.Enum.UserInputType.Touch }
end

return function(t)
	t.test("the stock art hides under a centred jump medallion, once per button", function()
		local deps, _, made, build = rig()
		local button = build()
		local holder = JumpSkin.skin(deps, button)
		t.expect(button.ImageTransparency == 1, "the stock sheet art is hidden")
		t.expect(holder.Parent == button and holder.Active == false, "on the button, input through")
		t.expect(
			near(holder.Size.X.Scale, ThumbPad.ART) and holder.Position.Y.Scale == 0.5,
			"centred"
		)
		local chits = #FakeUi.all(made, "Frame")
		t.expect(JumpSkin.skin(deps, button) == holder, "a second skin returns the first")
		t.expect(#FakeUi.all(made, "Frame") == chits, "and builds nothing")
	end)

	t.test("a touch sinks the medallion and the release springs it back", function()
		local deps, log, _, build = rig()
		local button = build()
		local holder = JumpSkin.skin(deps, button)
		local rbx = deps.rbx
		button.InputBegan:Fire(touch(rbx))
		t.expect(near(holder.Position.Y.Scale, 0.5 + ThumbPad.SINK), "sunk onto its shadow")
		button.InputEnded:Fire(touch(rbx))
		t.expect(holder.Position.Y.Scale == 0.5, "back at rest")
		t.expect(
			table.find(log.tweens, "press") and table.find(log.tweens, "rest"),
			"Motion presets"
		)
		local before = #log.tweens
		button.InputBegan:Fire({ UserInputType = rbx.Enum.UserInputType.MouseButton1 })
		t.expect(#log.tweens == before, "a mouse never presses the touch jump")
	end)

	t.test("mount dresses the button now and every one built later", function()
		local deps, _, _, build = rig()
		local first = build()
		local stop = JumpSkin.mount(deps)
		t.expect(first:FindFirstChild(JumpSkin.NAME) ~= nil, "the button that was there")
		first.Parent.Parent.Parent = nil -- the PlayerModule tears its controls down
		local second = build()
		deps.root.DescendantAdded:Fire(second)
		t.expect(second:FindFirstChild(JumpSkin.NAME) ~= nil, "the rebuilt one")
		stop()
		second.Parent.Parent.Parent = nil
		local third = build()
		deps.root.DescendantAdded:Fire(third)
		t.expect(third:FindFirstChild(JumpSkin.NAME) == nil, "nothing after the disconnect")
	end)

	t.test("a second TouchGui built beside the old one is dressed too (12-27)", function()
		local deps, _, _, build = rig()
		local first = build()
		local stop = JumpSkin.mount(deps)
		local second = build() -- the old controls are still in PlayerGui
		deps.root.DescendantAdded:Fire(second)
		t.expect(first:FindFirstChild(JumpSkin.NAME) ~= nil)
		t.expect(second:FindFirstChild(JumpSkin.NAME) ~= nil, "not just the first one found")
		t.expect(second.ImageTransparency == 1, "its stock art hidden")
		stop()
	end)
end
