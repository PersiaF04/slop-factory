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
				slots = { lives = {}, wave = {}, next = {}, pace = {}, boss = {} },
				bonus = Defence.NEXT_WAVE_BONUS,
				preview = Defence.spawnList,
				speed = function()
					sent += 10
				end,
				skip = function()
					sent += 100
				end,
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
			-- The preview reads the shared wave table: wave 1's march is four Scouts.
			local nextChip = layer:FindFirstChild("DefenceNext") :: any
			t.expect(
				nextChip.Visible
					and (nextChip:FindFirstChild("Preview", true) :: any).Text
						== "Next: 4 Scout",
				"the preview names the wave being built"
			)
			-- Pace: the 2x chip shows wherever its remote exists; the vote needs a crew.
			local pace = layer:FindFirstChild("DefencePace") :: any
			local speedChip = pace:FindFirstChild("Speed", true) :: any
			local voteChip = pace:FindFirstChild("Vote", true) :: any
			t.expect(
				pace.Visible
					and speedChip.Visible
					and speedChip.Text == "1×"
					and not voteChip.Visible,
				"2x shows on its remote; solo hides the vote"
			)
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
			-- Co-op: a second breeze row raises the skip vote; a boss wave pools walker HP.
			hud.render({
				phase = "wave",
				wave = 10,
				cleared = 9,
				lives = 18,
				breeze = { [me] = 480, [{ Name = "Crew" }] = 200 },
				speed = 2,
				votes = 1,
				enemies = {
					{ id = 1, typeId = "walker", boss = true, hp = 60, maxHp = 160 },
					{ id = 2, typeId = "walker", boss = true, hp = 20, maxHp = 160 },
					{ id = 3, typeId = "scout", hp = 9, maxHp = 12 },
				},
			})
			t.expect(voteChip.Visible and voteChip.Text == "Skip 1/2", voteChip.Text)
			t.expect(speedChip.Text == "2×", speedChip.Text)
			local bossBar = layer:FindFirstChild("DefenceBoss") :: any
			local fill = bossBar:FindFirstChild("Fill", true) :: any
			t.expect(
				bossBar.Visible
					and (bossBar:FindFirstChild("Name", true) :: any).Text == "Sovereign Walker"
					and fill.Size.X.Scale == 0.25, -- 80 hp of 320 pooled
				`the boss bar pools walker hp: {fill.Size.X.Scale}`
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
