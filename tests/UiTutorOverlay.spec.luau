-- UiTutorOverlay (#1774): the generic tutorial pill — step text, step dots lit to index,
-- and the arrow+ring aimed at a named HUD element. A nil step hides it all; a missing
-- target still shows the line.
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any
local function mount(aims: { [string]: any })
	local layer = roblox.Instance.new("Frame")
	layer.AbsolutePosition, layer.AbsoluteSize =
		roblox.Vector2.new(0, 0), roblox.Vector2.new(390, 844)
	local pulsed = {}
	local api = require("../templates/simulator/src/client/ui/TutorOverlay").mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		motion = {
			scale = function(gui, kind)
				pulsed[kind] = gui.Name
			end,
		},
		phone = true,
		Fit = { apply = function() end },
		slot = {},
		layer = layer,
		place = function(rect)
			return { x = rect.x + rect.w / 2, y = rect.y - 10, down = false }
		end,
		aim = function(name)
			return aims[name]
		end,
	} :: any)
	return { api = api, layer = layer, pulsed = pulsed }
end
return function(t)
	t.test("the pill reads the step's text; a nil step hides it", function()
		local m = mount({})
		m.api.render({ text = "Tap when the marker hits centre", index = 2, of = 3 })
		local root = m.layer.TutorOverlay
		local line = root:FindFirstChild("Line", true)
		t.expect(root.Visible and line.Text == "Tap when the marker hits centre", "line")
		m.api.render(nil)
		t.expect(not root.Visible, "nil hides")
	end)
	t.test("the arrow and ring mark a HUD element; no target still shows the line", function()
		local pad = roblox.Instance.new("TextButton")
		pad.Name, pad.Visible = "DiveJumpPad", true
		pad.AbsolutePosition, pad.AbsoluteSize =
			roblox.Vector2.new(100, 200), roblox.Vector2.new(80, 44)
		local m = mount({ DiveJumpPad = pad })
		pad.Parent = m.layer
		m.api.render({ text = "Step on the jump pad", aim = "DiveJumpPad", index = 1, of = 4 })
		t.expect(m.layer.TutorArrow.Visible and m.layer.TutorRing.Visible, "aimed")
		t.expect(m.layer.TutorRing.Size.X.Offset == 80 + 12, "ring hugs the rect")
		t.expect(m.pulsed.pulse == "TutorRing", "motion pulse, gated by the dep")
		m.api.render({ text = "Keep flying", index = 2, of = 4 })
		t.expect(
			m.layer.TutorOverlay.Visible and not m.layer.TutorArrow.Visible,
			"line without an aim"
		)
	end)
end
