-- The Critter Defence edge HUD (#1611): the Anchor's lives and run Breeze top-left, the
-- wave and the GO early call top-right — hidden until joined, every number the server's,
-- GO only while building with the early-call bonus under it, the held/lost line when done.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")

return function(t)
	t.test(
		"the edge chips retexture on sync: join gates, GO rides the build phase, done ends it",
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
				slots = { lives = {}, wave = {} },
				bonus = Defence.NEXT_WAVE_BONUS,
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
			local lives = layer.DefenceLives :: any
			local wave = layer.DefenceWave :: any
			hud.render({ phase = "build", wave = 0, cleared = 0, lives = 20, breeze = {} })
			t.expect(not lives.Visible and not wave.Visible, "hidden before joining")
			-- Someone else's run is in its 7th wave: a hub player who never joined sees nothing.
			hud.render({ phase = "wave", wave = 7, cleared = 6, lives = 14, breeze = {} })
			t.expect(not lives.Visible and not wave.Visible, "another player's run stays off")
			joined = true
			hud.render({
				phase = "build",
				wave = 0,
				cleared = 0,
				lives = 20,
				left = 9.4,
				breeze = { [me] = 120 },
			})
			local anchor = (lives:FindFirstChild("Anchor", true) :: any).Text
			local banked = (lives:FindFirstChild("Breeze", true) :: any).Text
			t.expect(anchor == "Anchor ♥ 20" and banked == "120 Breeze", `{anchor} / {banked}`)
			local waveText = (wave:FindFirstChild("Wave", true) :: any).Text
			local go = wave:FindFirstChild("Go", true) :: any
			local early = (wave:FindFirstChild("Early", true) :: any).Text
			t.expect(waveText == "Wave 1", `the chip names the wave: {waveText}`)
			t.expect(go.Visible and go.Text == "GO! 10", `GO counts the build clock: {go.Text}`)
			t.expect(early == "+25 Breeze early", `the bonus sits under GO: {early}`)
			hud.render({
				phase = "wave",
				wave = 7,
				cleared = 6,
				lives = 14,
				breeze = { [me] = 480 },
			})
			anchor = (lives:FindFirstChild("Anchor", true) :: any).Text
			waveText = (wave:FindFirstChild("Wave", true) :: any).Text
			t.expect(
				anchor == "Anchor ♥ 14" and waveText == "Wave 7" and not go.Visible,
				`{anchor} / {waveText}`
			)
			hud.render({ phase = "done", wave = 30, cleared = 30, lives = 4, breeze = {} })
			t.expect((wave:FindFirstChild("Early", true) :: any).Text == Defence.TEXT.done)
			hud.render({ phase = "done", wave = 22, cleared = 21, lives = 0, breeze = {} })
			t.expect((wave:FindFirstChild("Early", true) :: any).Text == Defence.TEXT.lost)
			for _, g in layer:GetDescendants() do
				if g:IsA("TextLabel") or g:IsA("TextButton") then
					t.expect(g.TextSize >= 14 and not g.TextScaled, "text never under 14")
				end
			end
			t.expect(sent == 0, "no free next-wave call")
		end
	)
end
