-- Motion (#1132): one family of short tweens, and one gate that snaps every change to its end
-- state under reduced motion or Effects: Lite.
local Motion = require("../templates/simulator/src/client/ui/Motion")

local function node(class: string): any
	return { ClassName = class, Name = class }
end

-- A Motion over fake TweenService and Instance, and the tweens it played.
local function rig(reduced: boolean?): (any, { any })
	local tweens = {}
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
			new = function(time, style, dir)
				return { time = time, style = style, dir = dir }
			end,
		},
		Enum = {
			EasingStyle = { Back = "Back", Quad = "Quad" },
			EasingDirection = { In = "In", Out = "Out" },
		},
		Instance = { new = node },
		reducedMotion = function()
			return reduced == true
		end,
	}
	return Motion.new(env), tweens
end

return function(t)
	t.test("presets: press 0.94, hover 1.05, open 0.85 -> 1 Back.Out, 0.10-0.18 s", function()
		local p = Motion.PRESET
		t.expect(p.press.scale == 0.94 and p.hover.scale == 1.05, "press and hover")
		t.expect(p.open.from == 0.85 and p.open.scale == 1 and p.open.style == "Back", "open")
		for name, preset in p do
			t.expect(preset.time >= 0.1 and preset.time <= 0.18, `{name} is a short tween`)
		end
	end)

	t.test("a preset tween plays with the preset's TweenInfo", function()
		local motion, made = rig()
		local label = node("TextLabel")
		t.expect(motion.enabled() and motion.tween(label, "fade", { TextTransparency = 1 }))
		t.expect(made[1].info.time == 0.14 and made[1].info.style == "Quad", "fade preset")
		t.expect(made[1].goal.TextTransparency == 1 and label.TextTransparency == nil, "tweened")
		t.expect(not pcall(motion.tween, label, "wobble", {}), "unknown presets fail loudly")
	end)

	t.test("reduced motion and Lite snap to the end state, no tweens", function()
		for _, lite in { false, true } do
			local motion, made = rig(not lite)
			motion.setLite(lite)
			t.expect(not motion.enabled(), "gated")
			local label = node("TextLabel")
			t.expect(motion.tween(label, "fade", { TextTransparency = 1 }) == nil, "no tween")
			t.expect(label.TextTransparency == 1 and #made == 0, "snapped")
		end
	end)
end
