-- The Critter Defence run strip (#1611 Part 4a): hidden until joined, wave/lives/Breeze from
-- the server, GO only while building, the held/lost line when done.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")

return function(t)
	t.test(
		"render only retextures: join gates it, GO rides the build phase, done ends it",
		function()
			local layer = roblox.Instance.new("Frame")
			local joined, sent = false, 0
			local me = { Name = "Tester" }
			local hud = require("../templates/simulator/src/client/ui/DefenceHud").mount({
				rbx = roblox,
				Theme = Theme,
				tokens = Theme.base,
				motion = nil,
				phone = true,
				Fit = { apply = function() end },
				slot = {},
				layer = layer,
				text = Defence.TEXT,
				fmt = tostring,
				me = me,
				send = function()
					sent += 1
				end,
				tap = function(_, fn)
					t.expect(fn ~= nil, "tap wires a callback")
				end,
				joined = function()
					return joined
				end,
			} :: any)
			local root = layer.DefenceBar :: any
			hud.render({ phase = "build", wave = 0, cleared = 0, lives = 20, breeze = {} })
			t.expect(not root.Visible, "hidden before joining")
			-- Someone else's run is in its 7th wave: a hub player who never joined sees nothing.
			hud.render({ phase = "wave", wave = 7, cleared = 6, lives = 14, breeze = {} })
			t.expect(not root.Visible, "another player's run stays off your screen")
			joined = true
			hud.render({
				phase = "build",
				wave = 0,
				cleared = 0,
				lives = 20,
				left = 9.4,
				breeze = { [me] = 120 },
			})
			local wave = (root:FindFirstChild("Wave", true) :: any).Text
			local line = (root:FindFirstChild("Line", true) :: any).Text
			t.expect(
				root.Visible and wave == "Wave 1" and line == "Lives 20 · 120 Breeze",
				`{wave} / {line}`
			)
			local go = root:FindFirstChild("Go", true) :: any
			t.expect(go.Visible and go.Text == "GO! 10", `GO counts the build clock: {go.Text}`)
			hud.render({
				phase = "wave",
				wave = 7,
				cleared = 6,
				lives = 14,
				breeze = { [me] = 480 },
			})
			wave = (root:FindFirstChild("Wave", true) :: any).Text
			line = (root:FindFirstChild("Line", true) :: any).Text
			t.expect(
				wave == "Wave 7" and line == "Lives 14 · 480 Breeze" and not go.Visible,
				`{wave} / {line}`
			)
			hud.render({ phase = "done", wave = 30, cleared = 30, lives = 4, breeze = {} })
			t.expect((root:FindFirstChild("Line", true) :: any).Text == Defence.TEXT.done)
			hud.render({ phase = "done", wave = 22, cleared = 21, lives = 0, breeze = {} })
			t.expect((root:FindFirstChild("Line", true) :: any).Text == Defence.TEXT.lost)
			for _, g in root:GetDescendants() do
				if g:IsA("TextLabel") then
					t.expect(g.TextSize >= 14 and not g.TextScaled, "text never under 14")
				end
			end
			t.expect(sent == 0, "no free next-wave call")
		end
	)
end
