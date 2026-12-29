-- UiTutorOverlay (#1774): the generic tutorial pill — step text, step dots lit to index,
-- and the arrow+ring aimed at a named HUD element or a world part re-projected each
-- frame. A nil step hides it all; a missing target still shows the line.
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any
local function mount(
	aims: { [string]: any },
	world: ((name: string) -> any?)?,
	point: any?,
	input: (() -> string)?
)
	local layer = roblox.Instance.new("Frame")
	layer.AbsolutePosition, layer.AbsoluteSize =
		roblox.Vector2.new(0, 0), roblox.Vector2.new(390, 844)
	local pulsed, frame = {}, {} :: { any }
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
		input = input,
		aim = function(name)
			return aims[name]
		end,
		world = world,
		project = point and function(pos)
			return point(pos)
		end,
		onFrame = function(fn)
			local conn = { fn = fn, dead = false }
			function conn.Disconnect()
				conn.dead = true
			end
			table.insert(frame, conn)
			return conn
		end,
		idle = {
			bob = function(gui)
				pulsed.bob = gui.Name
			end,
		},
	} :: any)
	return { api = api, layer = layer, pulsed = pulsed, frame = frame }
end
return function(t)
	t.test("the pill reads the step's text, lit dots run to index of `of`", function()
		local m = mount({})
		m.api.render({ text = "Tap when the marker hits centre", index = 2, of = 3 })
		local root = m.layer.TutorOverlay
		local line = root:FindFirstChild("Line", true)
		t.expect(root.Visible and line.Text ~= "", "line")
		t.expect(line.TextWrapped and line.TextScaled, "the line wraps instead of truncating")
		t.expect(line.TextTruncate == roblox.Enum.TextTruncate.None, "no truncation")
		-- TextFits needs the layout engine (Studio-only); the spec pins the geometry
		-- that guarantees it: the line's px height holds two FredokaOne lines at 14.
		t.expect(
			root.Size.Y.Offset >= 62 and line.Size.Y.Scale * root.Size.Y.Offset >= 2 * 14 * 1.4,
			"two wrapped lines fit the pill"
		)
		local face = root.Paper
		t.expect(face.Dot1.Visible and face.Dot3.Visible and not face.Dot4.Visible, "three dots")
		t.expect(
			face.Dot2.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent)
				and face.Dot3.BackgroundColor3 ~= roblox.Color3.fromHex(Theme.base.accent),
			"lit to index"
		)
		t.expect(face.Dot3.UIStroke ~= nil, "an ink rim keeps an unlit dot visible")
		t.expect(
			face.Dot1.Position.X.Scale < face.Dot2.Position.X.Scale
				and face.Dot2.Position.X.Scale < face.Dot3.Position.X.Scale,
			"dots light left to right"
		)
		t.expect(math.abs(face.Dot2.Position.X.Scale - 0.5) < 1e-4, "row centred on `of`")
		m.api.render(nil)
		t.expect(not root.Visible, "nil hides")
	end)
	t.test("an input-specific line replaces the step's default copy", function()
		local m = mount({}, nil, nil, function()
			return "gamepad"
		end)
		m.api.render({ text = "Tap it", input = { gamepad = "Press R2" }, index = 1, of = 2 })
		local line = m.layer.TutorOverlay:FindFirstChild("Line", true)
		t.expect(line.Text == "Press R2", "gamepad copy")
		m.api.render({ text = "Tap it", input = { keyboard = "Press F" }, index = 1, of = 2 })
		t.expect(line.Text == "Tap it", "unknown inputs fall back")
	end)
	t.test("the arrow and ring mark a HUD element; no target still shows the line", function()
		local pad = roblox.Instance.new("TextButton")
		pad.Name, pad.Visible = "jumpButton", true
		pad.AbsolutePosition, pad.AbsoluteSize =
			roblox.Vector2.new(100, 200), roblox.Vector2.new(80, 44)
		local m = mount({ jumpButton = pad })
		pad.Parent = m.layer
		m.api.render({ text = "Hold jump to flare", aim = "jumpButton", index = 3, of = 4 })
		t.expect(m.layer.TutorArrow.Visible and m.layer.TutorRing.Visible, "aimed")
		local ring = m.layer.TutorRing
		t.expect(ring.Size.X.Offset == 96 and ring.Size.Y.Offset == 96, "a 96 px circle")
		t.expect(ring.UICorner.CornerRadius == roblox.UDim.new(1, 0), "round, not square")
		t.expect(m.pulsed.pulse == "TutorRing", "motion pulse, gated by the dep")
		t.expect(m.pulsed.bob == "TipBox", "the pointer bobs toward its target")
		m.api.render({ text = "Keep flying", index = 2, of = 4 })
		t.expect(
			m.layer.TutorOverlay.Visible and not m.layer.TutorArrow.Visible,
			"line without an aim"
		)
	end)
	t.test("a world part projects to a square and follows each frame it shows", function()
		local at = { x = 200, y = 300, on = true }
		local m = mount({}, function(name)
			return if name == "DiveJumpPad" then "pos" else nil
		end, function()
			return at.x, at.y, at.on
		end)
		m.api.render({ text = "Step on the jump pad", aim = "DiveJumpPad", index = 1, of = 4 })
		local ring = m.layer.TutorRing
		t.expect(ring.Visible and ring.Size.X.Offset == 44, "projected square: 28 + 16 rim")
		t.expect(#m.frame == 1, "following onFrame")
		at.x = 60
		m.frame[1].fn()
		t.expect(math.abs(ring.Position.X.Offset - 60) < 0.5, "re-projected")
		m.api.render({ text = "Next", index = 2, of = 4 })
		t.expect(m.frame[1].dead, "old step's follow disconnects")
		at.on = false
		m.api.render({ text = "And again", aim = "DiveJumpPad", index = 3, of = 4 })
		t.expect(m.layer.TutorOverlay.Visible and not ring.Visible, "off-screen: line only")
		t.expect(#m.frame == 2, "an off-screen world target still follows")
		at.on = true
		m.frame[2].fn()
		t.expect(ring.Visible, "the marker appears when the target turns visible")
	end)
	t.test("a scaled Stage's markers use its unscaled units", function()
		local pad = roblox.Instance.new("TextButton")
		pad.Name, pad.Visible = "jumpButton", true
		pad.AbsolutePosition, pad.AbsoluteSize =
			roblox.Vector2.new(100, 200), roblox.Vector2.new(80, 44)
		local m = mount({ jumpButton = pad })
		local scale = roblox.Instance.new("UIScale")
		scale.Name, scale.Scale, scale.Parent = "LayoutScale", 2, m.layer
		pad.Parent = m.layer
		m.api.render({ text = "Tap", aim = "jumpButton", index = 1, of = 2 })
		local ring = m.layer.TutorRing
		t.expect(
			ring.Position.X.Offset == 70 and ring.Position.Y.Offset == 111,
			"screen px / scale"
		)
		t.expect(ring.Size.X.Offset == 56, "the target's unscaled size")
	end)
	t.test("a target in a hidden ancestor gets no arrow, only the line", function()
		local pad = roblox.Instance.new("TextButton")
		pad.Name, pad.Visible = "DiveJumpPad", true
		pad.AbsolutePosition, pad.AbsoluteSize =
			roblox.Vector2.new(100, 200), roblox.Vector2.new(80, 44)
		local panel = roblox.Instance.new("Frame")
		panel.Visible = false
		pad.Parent, panel.Parent = panel, nil
		local m = mount({ DiveJumpPad = pad })
		panel.Parent = m.layer
		m.api.render({ text = "Step on the jump pad", aim = "DiveJumpPad", index = 1, of = 4 })
		t.expect(m.layer.TutorOverlay.Visible, "the line still shows")
		t.expect(
			not m.layer.TutorArrow.Visible and not m.layer.TutorRing.Visible,
			"no markers on a hidden target"
		)
	end)
end
