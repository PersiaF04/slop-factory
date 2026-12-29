-- Ring Rush's HUD (#1756 G3, #1815): renders the sync's `hud` fields on the mgRing strip —
-- the clock warms under 5 s and pulses once a second under 3 s, the combo bumps on a pass
-- and tips off (UI `drop` preset) to ×1 on a break, a Perfect! pop chip floats below the
-- clock on inner passes, and render(nil) hides the strip.
local FakeUi = require("./FakeUi")
local RingCourse = require("../templates/simulator/src/shared/RingCourse")
local RingHud = require("../templates/simulator/src/client/ui/RingHud")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local rbx, made = FakeUi.world()
	local scales, tweens, delays = {}, {}, {}
	local motion = {
		enabled = function()
			return true
		end,
		scale = function(g: any, name: string)
			table.insert(scales, { g.Name, name })
		end,
		tween = function(g: any, name: string, _goal: any)
			table.insert(tweens, { g.Name, name })
		end,
	}
	local hud = RingHud.mount({
		rbx = rbx,
		theme = Theme,
		S = RingCourse,
		Fit = { apply = function() end },
		slot = {},
		layer = {},
		motion = motion,
		delay = function(_t: number, f: any)
			table.insert(delays, f)
		end,
		phone = true,
	})
	return { hud = hud, made = made, scales = scales, tweens = tweens, delays = delays, rbx = rbx }
end

local function find(r: any, name: string): any
	for _, node in r.made do
		if node.Name == name then
			return node
		end
	end
	return nil
end

return function(t)
	t.test("the HUD draws hud fields; the clock warms under 5 s", function()
		local r = rig()
		r.hud.render({ ring = 7, of = 20, left = 12.4, combo = 6, perfect = 0 })
		t.expect(r.hud.root.Visible == true, "strip shows")
		t.expect(find(r, "Clock").Text == "0:12.4", "clock m:ss.t")
		t.expect(find(r, "Ring").Text == "Ring 7/20", "ring of count")
		t.expect(find(r, "Combo").Text == "×6", "combo")
		t.expect(
			find(r, "Clock").TextColor3 == r.rbx.Color3.fromHex(Theme.base.ink),
			"ink over 5 s"
		)
		r.hud.render({ ring = 7, of = 20, left = 4.9, combo = 6, perfect = 0 })
		t.expect(
			find(r, "Clock").TextColor3 == r.rbx.Color3.fromHex(Theme.base.accent),
			"warm under 5 s"
		)
	end)

	t.test("under 3 s the clock pulses once a second; a break drops the combo", function()
		local r = rig()
		r.hud.render({ ring = 1, of = 20, left = 2.9, combo = 6, perfect = 0 })
		r.hud.render({ ring = 1, of = 20, left = 2.8, combo = 6, perfect = 0 })
		local pulses = 0
		for _, s in r.scales do
			pulses += if s[1] == "ClockChip" then 1 else 0
		end
		t.expect(pulses == 1, "one clock pulse per whole second")
		r.hud.render({ ring = 4, of = 20, left = 9, combo = 1, perfect = 0 })
		t.expect(#r.tweens == 1 and r.tweens[1][2] == "drop", "the chip tips off")
		t.expect(find(r, "Combo").Text == "×1", "combo reads ×1")
	end)

	t.test("a perfect pops the chip then hides; render(nil) hides the strip", function()
		local r = rig()
		r.hud.render({ ring = 2, of = 20, left = 10, combo = 2, perfect = 1 })
		t.expect(find(r, "PopChip").Visible == true, "the pop shows")
		t.expect(find(r, "Bonus").Text == "+2.3s", "bonus seconds (#1756: 1.65 + 0.65)")
		for _, f in r.delays do
			f()
		end
		t.expect(find(r, "PopChip").Visible == false, "the pop fades")
		r.hud.render(nil)
		t.expect(r.hud.root.Visible == false, "nil hides")
	end)

	t.test("every ink label sits on an opaque chip so TextInk keeps it dark", function()
		local r = rig()
		r.hud.render({ ring = 1, of = 20, left = 10, combo = 1, perfect = 0 })
		for _, node in r.made do
			if node.ClassName == "TextLabel" then
				local p = node.Parent
				t.expect(
					p ~= nil and p.BackgroundTransparency == 0,
					`{node.Name} has an opaque fill`
				)
			end
		end
	end)
end
