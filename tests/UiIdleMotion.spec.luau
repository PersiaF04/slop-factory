-- IdleMotion (#1144): quiet idle loops that the engine repeats, paused while hidden and
-- stopped back at rest under reduced motion or Effects: Lite.
local IdleMotion = require("../templates/simulator/src/client/ui/IdleMotion")
local Motion = require("../templates/simulator/src/client/ui/Motion")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any

-- An IdleMotion over real Lune instances, fake tweens and a hand-cranked check clock.
local function rig()
	local made, pending, on = {}, {}, { enabled = true }
	local motion = Motion.new({
		TweenInfo = { new = table.pack },
		Enum = roblox.Enum,
		reducedMotion = function()
			return not on.enabled
		end,
	} :: any)
	local function create(_, inst, info, goal)
		local tw: any = { inst = inst, info = info, goal = goal }
		for _, verb in { "Play", "Pause", "Cancel" } do
			tw[verb] = function()
				tw.state = verb
			end
		end
		table.insert(made, tw)
		return tw
	end
	local idle = IdleMotion.new({
		rbx = roblox,
		theme = Theme,
		motion = motion,
		loops = Motion.IDLE,
		tweens = { Create = create },
		delay = function(_, fn)
			table.insert(pending, fn)
		end,
	})
	local function tick()
		table.remove(pending, 1)()
	end
	return idle, made, tick, roblox.Instance.new("ScreenGui"), on, pending
end

return function(t)
	t.test("a shown piece plays its loop; hidden pauses it; shown again resumes", function()
		local idle, made, tick, screen = rig()
		local panel, sail = roblox.Instance.new("Frame"), roblox.Instance.new("Frame")
		sail.Parent, panel.Parent = panel, screen
		idle.sway(sail)
		tick()
		t.expect(#made == 1 and made[1].state == "Play" and made[1].info[4] == -1, "loops")
		t.expect(sail.Rotation == -Motion.IDLE.sway.size and made[1].goal.Rotation > 0, "swings")
		panel.Visible = false -- an ancestor hides it
		tick()
		t.expect(made[1].state == "Pause", "paused while hidden")
		panel.Visible = true
		tick()
		t.expect(#made == 1 and made[1].state == "Play", "the same tween resumes")
	end)

	t.test("reduced motion stops a loop at rest; it starts afresh once motion is back", function()
		local idle, made, tick, screen, on = rig()
		local sail = roblox.Instance.new("Frame")
		sail.Parent = screen
		idle.sway(sail)
		tick()
		on.enabled = false
		tick()
		t.expect(made[1].state == "Cancel" and sail.Rotation == 0, "back at rest")
		on.enabled = true
		tick()
		t.expect(#made == 2 and made[2].state == "Play", "a fresh loop")
	end)

	t.test("off-screen pieces never start; removed ones drop; destroy ends the checks", function()
		local idle, made, tick, screen, _, pending = rig()
		local a, b = roblox.Instance.new("Frame"), roblox.Instance.new("Frame")
		a.Parent, b.Parent = screen, roblox.Instance.new("Folder") -- b sits under no ScreenGui
		idle.sway(a)
		idle.sway(b)
		tick()
		t.expect(#made == 1, "only the shown piece tweens")
		a.Parent = nil
		tick()
		t.expect(made[1].state == "Cancel" and a.Rotation == 0, "the old HUD's loop is cancelled")
		idle.destroy()
		tick()
		t.expect(#pending == 0, "no more checks")
	end)

	t.test("bob floats the gift a few px up and back, and rests where it was", function()
		local idle, made, tick, screen, on = rig()
		local icon = roblox.Instance.new("Frame")
		icon.Position, icon.Parent = roblox.UDim2.fromScale(0.5, 0.1), screen
		idle.bob(icon)
		tick()
		t.expect(made[1].goal.Position.Y.Offset == -Motion.IDLE.bob.size and made[1].info[5])
		on.enabled = false
		tick()
		t.expect(made[1].state == "Cancel" and icon.Position == roblox.UDim2.fromScale(0.5, 0.1))
	end)

	t.test("shine: an untappable chalk band in the button's shape sweeps, then rests", function()
		local idle, made, tick, screen = rig()
		local button = roblox.Instance.new("TextButton")
		roblox.Instance.new("UICorner").Parent = button
		button.Parent = screen
		idle.shine(button)
		local band = button:FindFirstChild("Shine")
		t.expect(band and not band.Active and band:FindFirstChildOfClass("UICorner"), "overlay")
		t.expect(band.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.chalk), "chalk token")
		t.expect(not band.Visible, "nothing shows before the loop runs")
		tick()
		local grad = band:FindFirstChildOfClass("UIGradient")
		t.expect(made[1].inst == grad and made[1].goal.Offset.X == 1 and band.Visible, "sweeps")
		t.expect(made[1].info[6] == Motion.IDLE.shine.gap and not made[1].info[5], "rests")
		idle.destroy()
		t.expect(made[1].state == "Cancel" and not band.Visible, "destroy hides it")
	end)
	t.test("a kept piece only pauses while unparented and plays again once re-homed", function()
		local idle, made, tick, screen = rig()
		local line = roblox.Instance.new("Frame")
		line.Parent = screen
		idle.sway(line, true)
		tick()
		line.Parent = nil -- Goal hints off
		tick()
		t.expect(made[1].state == "Pause", "paused, not forgotten")
		line.Parent = screen
		tick()
		t.expect(#made == 1 and made[1].state == "Play", "the same loop plays on")
	end)
end
