-- The defence tutorial overlay (#1611): each DefenceSync step shows its one line and an
-- arrow+ring on the control it names; a world pad tracks through the injected frame hook;
-- a missing target still shows the line; an unknown or absent step hides it all.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")

local function mount(overrides: { [string]: any })
	local layer = roblox.Instance.new("Frame")
	layer.Name = "HUD"
	layer.AbsolutePosition, layer.AbsoluteSize =
		roblox.Vector2.new(0, 0), roblox.Vector2.new(800, 360)
	local go = roblox.Instance.new("TextButton")
	go.Name, go.Visible = "Go", true
	go.AbsolutePosition, go.AbsoluteSize = roblox.Vector2.new(600, 20), roblox.Vector2.new(80, 44)
	go.Parent = layer
	local frame: { any } = {}
	local api = require("../templates/simulator/src/client/ui/DefenceTutor").mount({
		rbx = roblox,
		Theme = Theme,
		tokens = Theme.base,
		motion = nil,
		phone = true,
		Fit = { apply = function() end },
		slot = {},
		layer = layer,
		text = Defence.TEXT.tutorial,
		place = function(rect: any)
			return { x = rect.x + rect.w / 2, y = rect.y + rect.h, down = false }
		end,
		aim = { go = go, wave = go, tray = overrides.tray, pad = overrides.pad },
		project = overrides.project,
		onFrame = function(fn)
			local conn = { fn = fn, dead = false }
			function conn.Disconnect()
				conn.dead = true
			end
			table.insert(frame, conn)
			return conn
		end,
	} :: any)
	return { api = api, layer = layer, go = go, frame = frame }
end

return function(t)
	t.test("every step's line fits the eight-word brief", function()
		-- #1714 owns the table: a line per shown step; "done" deliberately has none.
		for _, step in { "place", "watch", "buy", "go" } do
			t.expect(Defence.TEXT.tutorial[step] ~= nil, `no tutorial line for {step}`)
		end
		for step, line in Defence.TEXT.tutorial do
			local words = 0
			for _ in string.gmatch(line, "%S+") do
				words += 1
			end
			t.expect(words <= 8, `{step}: {words} words over the eight-word cap`)
		end
	end)

	t.test("go points the arrow and ring at the GO chip, done folds away", function()
		local m = mount({})
		m.api.render("go")
		local root = (m.layer :: any).DefenceTutor :: any
		local arrow, ring = (m.layer :: any).TutorArrow :: any, (m.layer :: any).TutorRing :: any
		t.expect(
			root.Visible
				and (root:FindFirstChild("Line", true) :: any).Text == Defence.TEXT.tutorial.go
		)
		t.expect(arrow.Visible and ring.Visible, "arrow + ring on the GO chip")
		-- The ring centres on the GO rect (600,20,80,44).
		t.expect(ring.Position == roblox.UDim2.fromOffset(640, 42))
		t.expect(ring.Size == roblox.UDim2.fromOffset(96, 96), "a circle: long side + 16 px rim")
		m.api.render("done") -- "done" carries no line: the overlay folds away
		t.expect(not root.Visible, "done shows none")
		m.api.render(nil)
		t.expect(not root.Visible, "no step: hidden")
		m.api.render("mystery")
		t.expect(not root.Visible, "an unknown step hides too")
	end)

	t.test("place tracks the projected pad each frame until the step ends", function()
		local padPos: any, projected = nil, 0
		local m = mount({
			pad = function()
				return padPos
			end,
			project = function(pos: any)
				projected += 1
				return pos.X + 100, pos.Y + 50, true
			end,
		})
		m.api.render("place") -- no pad yet: the line shows, nothing to aim at
		t.expect((m.layer :: any).DefenceTutor.Visible and not (m.layer :: any).TutorArrow.Visible)
		padPos = roblox.Vector3.new(10, 0, 20)
		m.api.render("place")
		local conn = m.frame[#m.frame]
		t.expect(conn ~= nil and not conn.dead, "the pad follows the camera each frame")
		conn.fn()
		local ring = (m.layer :: any).TutorRing :: any
		-- Projected (110,50): the 28 px pad rect centres on it.
		t.expect(ring.Visible and ring.Position == roblox.UDim2.fromOffset(110, 50))
		t.expect(projected >= 2, "re-projected on the tracked frame")
		m.api.render("go")
		t.expect(conn.dead, "leaving the step drops the frame hook")
	end)

	t.test("buy without the tray still shows its line, no arrow", function()
		local m = mount({
			tray = function()
				return nil
			end,
		})
		m.api.render("buy")
		t.expect((m.layer :: any).DefenceTutor.Visible and not (m.layer :: any).TutorArrow.Visible)
	end)
end
