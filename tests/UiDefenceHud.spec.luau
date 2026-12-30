-- The Critter Defence edge HUD (#1611): the Anchor's lives and run Breeze top-left, the
-- wave and the GO early call top-right — hidden until joined, every number the server's,
-- GO only while building with the early-call bonus under it, the held/lost line when done.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")
local ComboMeter = require("../templates/simulator/src/shared/ComboMeter")
local Icons = require("../templates/simulator/src/shared/Icons")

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
				slots = { wave = {}, go = {}, next = {}, pace = {}, boss = {} },
				topbar = layer,
				scale = function()
					return 1
				end,
				art = Icons.ART,
				statIcon = function()
					return roblox.Instance.new("Frame")
				end,
				rules = ComboMeter,
				buildFor = Defence.BUILD_BREAK,
				bonus = Defence.NEXT_WAVE_BONUS,
				preview = Defence.spawnList,
				isBoss = Defence.isBoss,
				enemies = Defence.ENEMIES,
				icon = function(typeId: string): any
					local art = roblox.Instance.new("Frame")
					art.Name = typeId
					return art
				end,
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
			local lives = layer.DefenceStats :: any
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
			-- The stats are two chips in the top bar's strip, not a pill over the board:
			-- heart + lives and the Breeze art + bank, icon and number each (#1893).
			local stats = layer:FindFirstChild("DefenceStats", true) :: any
			local livesChip = stats and (stats:FindFirstChild("Lives") :: any)
			local breezeChip = stats and (stats:FindFirstChild("Breeze") :: any)
			t.expect(
				stats.Visible and livesChip ~= nil and breezeChip ~= nil,
				"the strip rows a lives chip and a breeze chip"
			)
			t.expect(
				(livesChip:FindFirstChild("Count") :: any).Text == "20"
					and (breezeChip:FindFirstChild("Count") :: any).Text == "120",
				"each chip's icon carries the number only"
			)
			t.expect(
				stats.Position == roblox.UDim2.fromOffset(16, 12)
					and stats:FindFirstChildOfClass("UIScale") ~= nil,
				"the row sits 16 px into the top bar and scales for tablet"
			)
			local waveText = (wave:FindFirstChild("Wave", true) :: any).Text
			local go = layer:FindFirstChild("Go", true) :: any -- the disc left the card (#1893)
			local early = (wave:FindFirstChild("Early", true) :: any).Text
			t.expect(waveText == "Wave 1", `the chip names the wave: {waveText}`)
			t.expect(
				wave:FindFirstChild("Wave", true).TextSize == Theme.size("number", true),
				"the phone wave chip rides the number role"
			)
			t.expect(go.Visible and go.Text == "GO!", `the disc reads just GO: {go.Text}`)
			t.expect(
				go:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil
					and (go:FindFirstChildOfClass("UISizeConstraint") :: any).MinSize
						== roblox.Vector2.new(44, 44),
				"GO is a disc on the 44 pt touch floor"
			)
			-- The countdown is the ring, not digits: 9.4 s of the 15 s break left.
			local halves = {}
			for _, g in go:GetDescendants() do
				if g:IsA("UIGradient") then
					table.insert(halves, g.Rotation)
				end
			end
			local r1, r2 = ComboMeter.ring(9.4 / Defence.BUILD_BREAK)
			local function near(want: number): boolean -- Rotation stores a float32
				for _, rot in halves do
					if math.abs(rot - want) < 0.01 then
						return true
					end
				end
				return false
			end
			t.expect(
				#halves == 2 and near(r1) and near(r2),
				`the ring drains the build clock: {r1}/{r2}`
			)
			t.expect(early == "+25 Breeze", `the bonus sits under GO: {early}`)
			-- The preview reads the shared wave table: wave 1's march is four Scouts,
			-- one icon-and-count chip.
			local nextChip = layer:FindFirstChild("DefenceNext") :: any
			local chip = nextChip:FindFirstChild("Chip1", true) :: any
			t.expect(
				nextChip.Visible
					and chip ~= nil
					and (chip:FindFirstChild("scout", true) :: any) ~= nil
					and (chip:FindFirstChild("Count", true) :: any).Text == "×4",
				"the preview rows the wave being built"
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
			local livesNum = (lives:FindFirstChild("Lives") :: any):FindFirstChild("Count") :: any
			waveText = (wave:FindFirstChild("Wave", true) :: any).Text
			t.expect(
				livesNum.Text == "14" and waveText == "Wave 7" and not go.Visible,
				`{livesNum.Text} / {waveText}`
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
	t.test("the build-break preview rows the next wave's drones: boss tab, wings, +N", function()
		local layer = roblox.Instance.new("Frame")
		local shakes, slides = 0, 0
		local me = { Name = "Tester" }
		local hud = require("../templates/simulator/src/client/ui/DefenceHud").mount({
			rbx = roblox,
			Theme = Theme,
			tokens = Theme.base,
			motion = {
				tween = function()
					slides += 1
				end,
			},
			phone = true,
			Fit = { apply = function() end },
			slots = { wave = {}, go = {}, next = {}, pace = {}, boss = {} },
			topbar = layer,
			art = Icons.ART,
			statIcon = function()
				return roblox.Instance.new("Frame")
			end,
			rules = ComboMeter,
			buildFor = Defence.BUILD_BREAK,
			bonus = Defence.NEXT_WAVE_BONUS,
			preview = Defence.spawnList,
			tutorial = Defence.TUTORIAL.waves,
			isBoss = Defence.isBoss,
			enemies = Defence.ENEMIES,
			icon = function(typeId: string): any
				local art = roblox.Instance.new("Frame")
				art.Name = typeId
				return art
			end,
			juice = {
				shake = function()
					shakes += 1
				end,
			},
			layer = layer,
			text = Defence.TEXT,
			fmt = tostring,
			me = me,
			send = function() end,
			tap = function() end,
			joined = function()
				return true
			end,
		} :: any)
		local nextCard = layer:FindFirstChild("DefenceNext") :: any
		local function build(w: number)
			hud.render({
				phase = "build",
				wave = w,
				cleared = w,
				lives = 20,
				left = 12,
				breeze = { [me] = 120 },
			})
		end
		local function march(w: number) -- the wave between two breaks
			hud.render({
				phase = "wave",
				wave = w,
				cleared = w - 1,
				lives = 18,
				breeze = { [me] = 120 },
			})
		end
		-- The row only lives on the build break: a running wave and a spent clock hide it.
		march(2)
		t.expect(not nextCard.Visible, "hidden while a wave marches")
		hud.render({
			phase = "build",
			wave = 2,
			cleared = 1,
			lives = 18,
			left = 0,
			breeze = { [me] = 120 },
		})
		t.expect(not nextCard.Visible, "hidden once the break's clock runs out")
		-- Wave 3's break previews wave 4's exact march: six Runners, then four Scouts.
		build(3)
		local chip1 = nextCard:FindFirstChild("Chip1", true) :: any
		local chip2 = nextCard:FindFirstChild("Chip2", true) :: any
		t.expect(
			nextCard.Visible
				and chip1.Icon:FindFirstChild("runner") ~= nil
				and chip1.Count.Text == "×6"
				and chip2.Icon:FindFirstChild("scout") ~= nil
				and chip2.Count.Text == "×4"
				and nextCard:FindFirstChild("BossTab", true) == nil,
			"the row lists wave 4's exact march"
		)
		hud.render(nil)
		t.expect(not nextCard.Visible, "render(nil) folds the row")
		-- Wave 8's break previews wave 9: the glider chip wears the wing, the
		-- runner's doesn't (ground towers can't hit flyers).
		march(4)
		build(8)
		local glideChip = nextCard:FindFirstChild("Chip1", true) :: any
		local runChip = nextCard:FindFirstChild("Chip2", true) :: any
		t.expect(
			(glideChip.Icon:FindFirstChild("Wing") :: any).Visible
				and not (runChip.Icon:FindFirstChild("Wing") :: any).Visible,
			"the flying glider wears the wing mark"
		)
		-- Wave 4's break previews boss wave 5: the accent tab, then the walker chip
		-- first even though the shared table lists it last.
		march(9)
		build(4)
		local tab = nextCard:FindFirstChild("BossTab", true) :: any
		local bossChip = nextCard:FindFirstChild("Chip2", true) :: any
		t.expect(
			tab ~= nil
				and (tab:FindFirstChild("Tab", true) :: any).Text == "BOSS"
				and bossChip.Icon:FindFirstChild("walker") ~= nil,
			"a boss wave opens on the accent tab and its own chip"
		)
		t.expect(shakes == 1, "the boss preview shook once on the way in")
		build(4)
		t.expect(shakes == 1, "one shake per break, not per sync")
		-- Wave 34's break previews endless boss wave 35: five kinds over the row's
		-- four cells, so the last is a "+3" tail.
		march(5)
		build(34)
		local more = nextCard:FindFirstChild("More4", true) :: any
		t.expect(more ~= nil and more.Text == "+3", "the tail counts the kinds that didn't fit")
		-- The card hugs its row: every cell is px-placed and the card's width is the
		-- cells' extent — a nested auto-size chain read short and let cells spill
		-- (round-3 capture). The icon is an explicit square; the count sits after it.
		local card = nextCard:FindFirstChild("Card") :: any
		local cells = 0
		for _, g in card:GetChildren() do
			if g:IsA("GuiObject") and g.Name ~= "Foot" then
				cells += 1
			end
		end
		t.expect(cells <= 4, `the row holds {cells} cells`)
		t.expect(
			(card:FindFirstChild("Foot") :: any) ~= nil and card.Size.X.Offset > 0,
			"the card sizes to its cells and wears the kraft foot"
		)
		local lastChip = nextCard:FindFirstChild("Chip2", true) :: any -- the tab is cell 1
		t.expect(
			lastChip.Icon.Size.X.Offset == lastChip.Icon.Size.Y.Offset
				and lastChip.Icon.Size.X.Offset >= 16,
			`the icon is a fixed square: {lastChip.Icon.Size.X.Offset}px`
		)
		t.expect(
			lastChip.Count.Position.X.Offset
				>= lastChip.Icon.Position.X.Offset + lastChip.Icon.Size.X.Offset,
			"the count always follows the icon"
		)
		t.expect(
			lastChip.Count.TextSize == Theme.size("number", true),
			"a count rides the number role"
		)
		for _, g in nextCard:GetDescendants() do
			if g:IsA("TextLabel") then
				t.expect(
					g.TextTruncate == roblox.Enum.TextTruncate.AtEnd,
					`{g:GetFullName()} truncates`
				)
			end
		end
		-- A guided run previews the tutorial's scripted waves, not spawnList: wave
		-- 0's break shows tutorial wave 1 — three scouts, not spawnList(1)'s four.
		march(35)
		hud.render({
			phase = "build",
			wave = 0,
			cleared = 0,
			step = "watch",
			lives = 20,
			left = 12,
			breeze = { [me] = 120 },
		})
		local tutChip = nextCard:FindFirstChild("Chip1", true) :: any
		t.expect(tutChip.Count.Text == "×3", `the tutorial's wave 1: {tutChip.Count.Text}`)
		t.expect(slides == 5, "the row slid in once per break")
	end)
	t.test(
		"the wave banner announces each wave once, BOSS on the accent, then drops (#2034)",
		function()
			local DefenceHud = require("../templates/simulator/src/client/ui/DefenceHud")
			local text = Defence.TEXT
			t.expect(DefenceHud.banner({ phase = "build", wave = 3 }, Defence.isBoss, text) == nil)
			t.expect(
				DefenceHud.banner({ phase = "wave", wave = 3 }, Defence.isBoss, text) == "Wave 3"
			)
			local line, boss = DefenceHud.banner({ phase = "wave", wave = 5 }, Defence.isBoss, text)
			t.expect(line == "Wave 5 · BOSS" and boss, `boss line: {line}`)
			local hold = DefenceHud.BANNER_HOLD
			t.expect(
				DefenceHud.bannerVisible(10, 10) and DefenceHud.bannerVisible(10, 10 + hold - 0.01)
			)
			t.expect(
				not DefenceHud.bannerVisible(10, 10 + hold) and not DefenceHud.bannerVisible(10, 9)
			)
			local layer, now, pending = roblox.Instance.new("Frame"), 0, {}
			local me = { Name = "Tester" }
			local hud = DefenceHud.mount({
				rbx = roblox,
				Theme = Theme,
				tokens = Theme.base,
				phone = true,
				Fit = { apply = function() end },
				slots = { wave = {}, go = {}, next = {}, pace = {}, boss = {}, banner = {} },
				topbar = layer,
				art = Icons.ART,
				statIcon = function()
					return roblox.Instance.new("Frame")
				end,
				rules = ComboMeter,
				buildFor = Defence.BUILD_BREAK,
				bonus = Defence.NEXT_WAVE_BONUS,
				isBoss = Defence.isBoss,
				enemies = Defence.ENEMIES,
				layer = layer,
				text = text,
				fmt = tostring,
				me = me,
				send = function() end,
				tap = function() end,
				joined = function()
					return true
				end,
				clock = function()
					return now
				end,
				after = function(_, fn)
					table.insert(pending, fn)
				end,
			} :: any)
			local banner = layer:FindFirstChild("DefenceBanner") :: any
			local label = banner:FindFirstChild("Text", true) :: any
			local function sync(phase: string, w: number)
				hud.render({
					phase = phase,
					wave = w,
					cleared = w - 1,
					lives = 20,
					breeze = { [me] = 0 },
				})
			end
			sync("build", 0)
			t.expect(not banner.Visible, "no banner on the build break")
			sync("wave", 4)
			local face = label.Parent
			t.expect(banner.Visible and label.Text == "Wave 4", label.Text)
			t.expect(
				face.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.ink)
					and label.TextColor3 == roblox.Color3.fromHex(Theme.base.chalk),
				"a normal wave reads chalk on ink"
			)
			now = 1
			sync("wave", 4)
			t.expect(banner.Visible and #pending == 1, "a repeat sync doesn't re-announce")
			now = hold + 0.1
			pending[1]()
			t.expect(not banner.Visible, "the hold runs out with no sync between")
			sync("build", 4)
			sync("wave", 5)
			t.expect(banner.Visible and label.Text == "Wave 5 · BOSS", label.Text)
			t.expect(
				face.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent)
					and label.TextColor3 == roblox.Color3.fromHex(Theme.base.ink),
				"a boss wave reads ink on the accent"
			)
			t.expect(label.TextSize >= 14 and label.TextTruncate == roblox.Enum.TextTruncate.AtEnd)
			hud.render(nil)
			t.expect(not banner.Visible, "leaving the run drops it")
			-- Rejoining on a build break inside the old hold shows nothing (#2163 review), and
			-- the left wave's delayed drop can't raise the banner after a later leave.
			sync("build", 5)
			t.expect(not banner.Visible, "a rejoin doesn't replay the last banner")
			sync("wave", 6)
			hud.render(nil)
			pending[#pending - 1]()
			t.expect(not banner.Visible, "a stale hold callback stays out of it")
		end
	)
end
