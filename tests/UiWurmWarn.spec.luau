-- WurmWarn spec (#1861 W2): the plume fires once per telling breach; the dust arc rides the
-- breach's screen edge and the chip counts down — only inside the tell and 2×BREACH_RADIUS;
-- render(nil) hides it all.
local WurmFight = require("../templates/simulator/src/shared/WurmFight")
local Theme = require("../templates/simulator/src/shared/Theme")
local WurmWarn = require("../templates/simulator/src/client/ui/WurmWarn")
local roblox = require("@lune/roblox") :: any

-- A fake head that breaks the sand (y = 0 off the pit) at t = 102 near (5, 0): breach at ≈ 102,
-- tell at ≈ 100.
local function head(t: number)
	return { X = 5, Y = if t >= 102 then 25 else -10, Z = 0 }
end

local function mountWarn(me: any, plumes: { any })
	return WurmWarn.mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		layer = roblox.Instance.new("Frame"),
		Fit = { apply = function() end },
		slot = {},
		fight = WurmFight,
		head = head,
		me = function()
			return me
		end,
		plume = function(x, z, at)
			table.insert(plumes, { x = x, z = z, at = at })
		end,
	})
end

return function(t)
	t.test("the arc and chip show only inside the tell and reach", function()
		local plumes = {}
		local api = mountWarn({ x = 4, z = 1 }, plumes)
		api.render({ now = 99 }) -- the breach is in the window but its tell hasn't started
		t.expect(not api.root.Visible, "no warning before the tell")
		t.expect(#plumes == 0, "no plume before the tell")
		api.render({ now = 100.5 }) -- telling, ~1.5 s to the breach
		t.expect(api.root.Visible and api.root.Chip.Visible, "warning shows in the tell")
		t.expect(api.root.Chip.Text.Text == "BREACH! 2s", "chip: " .. api.root.Chip.Text.Text)
		t.expect(#plumes == 1, "the tell fires one plume")
		t.expect(plumes[1].x == 5 and plumes[1].z == 0, "plume lands at the breach")
		api.render({ now = 100.9 })
		t.expect(#plumes == 1, "the same breach doesn't plume twice")
		api.render({ now = 102.2 }) -- past `at`: it breached already
		t.expect(not api.root.Visible, "no warning once it breached")
		api.render(nil)
		t.expect(not api.root.Chip.Visible, "render(nil) hides it all")
	end)

	t.test("the arc rides the breach's edge; out of reach hides", function()
		local plumes = {}
		local right = mountWarn({ x = 4, z = 1 }, plumes)
		right.render({ now = 100.5 }) -- breach at x = 5 is to the right of x = 4
		t.expect(right.root.Arc.Position.X.Scale == 1, "arc on the right edge")
		local left = mountWarn({ x = 7, z = 1 }, plumes)
		left.render({ now = 100.5 }) -- ...and to the left of x = 7
		t.expect(left.root.Arc.Position.X.Scale == 0, "arc on the left edge")
		local far = mountWarn({ x = 500, z = 0 }, plumes)
		far.render({ now = 100.5 })
		t.expect(not far.root.Visible, "out of reach: no warning")
		t.expect(#plumes == 3, "the plume still fires for a far breach")
	end)
end
