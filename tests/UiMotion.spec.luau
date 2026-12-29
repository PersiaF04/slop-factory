-- Motion (#1132): one family of short tweens, and one gate that snaps every change to its end
-- state under reduced motion or Effects: Lite.
local Motion = require("../templates/simulator/src/client/ui/Motion")
local Spring = require("../packages/framework/src/Spring")

local all: { any } = {} -- every fake instance, for FindFirstChild
local function node(class: string): any
	local n: any = { ClassName = class, Name = class }
	function n.FindFirstChild(self, name: string)
		for _, k in all do
			if k.Parent == self and k.Name == name then
				return k
			end
		end
		return nil
	end
	table.insert(all, n)
	return n
end

-- A Motion over fake TweenService and Instance, and the tweens it played.
local function rig(reduced: boolean?): (any, { any }, { any })
	local tweens, steps = {}, {}
	local env: any = {
		tweens = {
			Create = function(_, inst, info, goal)
				local tw: any = { inst = inst, info = info, goal = goal, Completed = {} }
				function tw.Play()
					table.insert(tweens, tw)
				end
				function tw.Completed.Once(_, fn)
					tw.done = fn
				end
				return tw
			end,
		},
		TweenInfo = {
			new = function(time, style, dir, repeats, reverses, gap)
				return {
					time = time,
					style = style,
					dir = dir,
					repeats = repeats,
					reverses = reverses,
					gap = gap,
				}
			end,
		},
		Enum = {
			EasingStyle = { Back = "Back", Quad = "Quad", Sine = "Sine" },
			EasingDirection = { In = "In", Out = "Out", InOut = "InOut" },
		},
		Instance = { new = node },
		reducedMotion = function()
			return reduced == true
		end,
		Spring = Spring,
		onStep = function(fn)
			table.insert(steps, fn)
			return function()
				table.remove(steps, table.find(steps, fn))
			end
		end,
	}
	return Motion.new(env), tweens, steps
end

return function(t)
	t.test("presets: press 0.94, hover 1.05, open 0.85 -> 1 Back.Out, 0.10-0.18 s", function()
		local p = Motion.PRESET
		t.expect(p.press.scale == 0.94 and p.hover.scale == 1.05, "press and hover")
		t.expect(p.open.from == 0.85 and p.open.scale == 1 and p.open.style == "Back", "open")
		for name, preset in p do
			local ui = name ~= "rise" -- the one world-FX preset: a pop that rises to be read
			t.expect(not ui or preset.time >= 0.1 and preset.time <= 0.18, `{name} is short`)
		end
		t.expect(p.rise.time <= 0.8, "pops clear quickly")
	end)

	t.test("idle loops (#1144): slow, gentle, repeated forever by the engine", function()
		local i = Motion.IDLE
		t.expect(i.sway.size >= 1 and i.sway.size <= 2, "a sail sways within 1-2 degrees")
		t.expect(i.bob.size <= 4 and i.shine.gap >= 2, "a small bob, a shine every few seconds")
		local motion = rig()
		local sway, shine = motion.loop("sway"), motion.loop("shine")
		t.expect(sway.time == i.sway.time and sway.style == "Sine", "the loop's own timing")
		t.expect(sway.repeats == -1 and sway.reverses and sway.gap == 0, "forever, mirrored")
		t.expect(shine.repeats == -1 and not shine.reverses and shine.gap == i.shine.gap, "rests")
		t.expect(not pcall(motion.loop, "wobble"), "unknown loops fail loudly")
	end)

	t.test("a preset tween plays with the preset's TweenInfo", function()
		local motion, made = rig()
		local label = node("TextLabel")
		t.expect(motion.enabled() and motion.tween(label, "fade", { TextTransparency = 1 }))
		t.expect(made[1].info.time == 0.14 and made[1].info.style == "Quad", "fade preset")
		t.expect(made[1].goal.TextTransparency == 1 and label.TextTransparency == nil, "tweened")
		t.expect(not pcall(motion.tween, label, "wobble", {}), "unknown presets fail loudly")
	end)

	-- Reduced motion snaps every tween. Lite gates only the costly juice through enabled():
	-- UI tweens are cheap, and under Auto most players (Roblox's "Automatic" quality) run Lite,
	-- so gating them there left the whole game static (Persia, 12-29: "looks underwhelming").
	t.test("reduced motion snaps to the end state, no tweens", function()
		local motion, made, steps = rig(true)
		t.expect(not motion.enabled() and not motion.ui(), "gated")
		local label = node("TextLabel")
		t.expect(motion.tween(label, "fade", { TextTransparency = 1 }) == nil, "no tween")
		local panel, seen, closed = node("Frame"), nil, false
		motion.open(panel)
		motion.close(panel, function()
			closed = true
		end)
		motion
			.spring(0, function(x)
				seen = x
			end)
			.set(0.6)
		t.expect(panel:FindFirstChild("MotionScale").Scale == 0.85 and closed, "closed at once")
		t.expect(label.TextTransparency == 1 and seen == 0.6 and #made + #steps == 0, "snapped")
	end)

	t.test("Lite keeps UI tweens but gates the costly juice", function()
		local motion, made = rig()
		motion.setLite(true)
		t.expect(not motion.enabled(), "particles, shakes and sways stay off")
		t.expect(motion.lite() and motion.ui(), "UI tweens still run")
		local label = node("TextLabel")
		t.expect(motion.tween(label, "fade", { TextTransparency = 1 }) ~= nil, "a tween")
		t.expect(#made == 1, "one tween made")
	end)

	t.test("open tweens a MotionScale wrapper; close calls back when done", function()
		local motion, made = rig()
		local panel = node("Frame")
		motion.open(panel)
		local s = panel:FindFirstChild("MotionScale")
		t.expect(s and s.Scale == 0.85 and made[1].goal.Scale == 1, "0.85 -> 1")
		local closed = false
		motion.close(panel, function()
			closed = true
		end)
		t.expect(not closed and made[2].goal.Scale == 0.85, "waits for the tween")
		made[2].done()
		t.expect(closed and panel:FindFirstChild("MotionScale") == s, "one wrapper, reused")
		t.expect(not pcall(motion.scale, panel, "fade"), "fade is not a scale preset")
	end)

	t.test("press follows GuiState onto the art, and disconnects", function()
		local motion, made = rig()
		local button, art, changed = node("ImageButton"), node("ImageLabel"), nil
		function button.GetPropertyChangedSignal(_, prop: string)
			t.expect(prop == "GuiState", "GuiState covers touch, mouse and pad")
			return {
				Connect = function(_, fn)
					changed = fn
					return {
						Disconnect = function()
							changed = nil
						end,
					}
				end,
			}
		end
		local off = motion.press(button, art)
		for i, state in { "Press", "Hover", "Idle" } do
			button.GuiState = { Name = state }
			changed()
			t.expect(made[i].goal.Scale == ({ 0.94, 1.05, 1 })[i], state)
		end
		t.expect(art:FindFirstChild("MotionScale") and not button:FindFirstChild("MotionScale"))
		off()
		t.expect(changed == nil, "disconnects")
	end)

	t.test("a spring retargets, settles on its goal and stops stepping", function()
		local motion, _, steps = rig()
		local seen = 0
		local s = motion.spring(0, function(x)
			seen = x
		end)
		s.set(1)
		s.set(0.5)
		t.expect(#steps == 1, "one frame hook per spring")
		for _ = 1, 600 do
			if steps[1] then
				steps[1](1 / 60)
			end
		end
		t.expect(seen == 0.5 and #steps == 0, `settled at {seen}`)
	end)
end
