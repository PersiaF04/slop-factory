-- The dune place's HUD (#1017): every slot fits every screen, a 390-wide phone first, the
-- balance mirrors leaderstats, Train and Back only send intents, the notice steps out, and
-- the dune place takes over only where publish.eventPlaceIds.dune names it.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local DuneHud = require("../templates/simulator/src/client/DuneHud")
local Fit = require("../packages/framework/src/device/Fit")
local Rules = require("../templates/simulator/src/shared/Rules")
local WurmFight = require("../templates/simulator/src/shared/WurmFight")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(startAt: number?)
	local r = { fired = {}, taps = {}, spice = 1234, into = roblox.Instance.new("Folder") }
	r.syncs, r.now, r.keys, r.worn, r.pointed, r.hits = {}, startAt or 0, {}, {}, 0, {}
	r.roars = 0
	local remotes = {
		WaitForChild = function(_, name)
			return {
				FireServer = function()
					table.insert(r.fired, name)
				end,
				OnClientEvent = {
					Connect = function(_, fn)
						r.syncs[name] = fn
					end,
				},
			}
		end,
	}
	r.hud = DuneHud.start({
		rules = Rules,
		fight = WurmFight,
		slots = Slots,
		rbx = roblox,
		theme = Theme,
		phone = true,
		remotes = remotes,
		into = r.into,
		balance = function()
			return r.spice
		end,
		event = Rules.eventView(require("../games/kite-rush/Config"), "dune").event,
		now = function()
			return r.now
		end,
		onBalance = function(fn)
			r.changed = fn
		end,
		bind = function(b, fn)
			r.taps[b.Name] = fn
		end,
		fit = function() end,
		keys = function(name, title, key, pad)
			r.keys[name] = { title = title, key = key, pad = pad }
		end,
		surfaced = function()
			r.pointed += 1
		end,
		roar = function()
			r.roars += 1
		end,
		hit = function(lost)
			table.insert(r.hits, lost)
		end,
		wear = function(node, icon)
			r.worn[node.Name] = icon
		end,
	})
	return r
end

return function(t)
	t.test("the balance mirrors leaderstats and the buttons send intents", function()
		local r = rig()
		local gui = r.into:FindFirstChild("DuneUI")
		t.expect(
			gui.Spice.Text.Text == string.format(Rules.DUNE_TEXT.spice, "1.2K"),
			gui.Spice.Text.Text
		)
		r.spice = 50000
		r.changed()
		t.expect(
			gui.Spice.Text.Text == string.format(Rules.DUNE_TEXT.spice, "50.0K"),
			gui.Spice.Text.Text
		)
		t.expect(
			gui.Spice.Text.TextXAlignment == roblox.Enum.TextXAlignment.Left,
			"the Spice count starts the bar"
		)
		t.expect(
			gui.Train.Text == Rules.DUNE_TEXT.train and gui.Back.Text == Rules.DUNE_TEXT.backShort
		)
		r.taps.Train()
		r.taps.Back() -- asks first
		r.taps.Back()
		-- Keyboard and gamepad too, through device/Actions (the pills are the touch inputs).
		t.expect(
			r.keys.DuneTrain.key == roblox.Enum.KeyCode.T
				and r.keys.DuneTrain.pad == roblox.Enum.KeyCode.ButtonR2
		)
		t.expect(
			r.keys.DuneBack.key
				and r.keys.DuneBack.pad
				and r.keys.DuneBack.title == Rules.DUNE_TEXT.back
		)
		t.expect(table.concat(r.fired, ",") == "DuneTrain,DuneBack")
	end)
	t.test("the dune pills and Spice wear #1194 icons, and their words carry no emoji", function()
		local r = rig()
		t.expect(r.worn.Spice == "spice" and r.worn.Train == "train" and r.worn.Back == "back")
		local text = Rules.DUNE_TEXT
		for _, line in { text.spice, text.train, text.backShort, text.quests, text.shop } do
			t.expect(
				not string.find(line, "[\240-\244]") and not string.find(line, "\226\172"),
				line
			)
		end
	end)
	t.test("DuneSync lands thermal and chest pay on the notice line", function()
		local r = rig()
		r.syncs.DuneSync("thermal", 50)
		t.expect(r.into.DuneUI.Notice.Text.Text == string.format(Rules.DUNE_TEXT.thermal, 50))
		r.syncs.DuneSync("chest", 250)
		t.expect(r.into.DuneUI.Notice.Text.Text == "Mesa chest! +250 Spice")
		r.syncs.DuneSync("back", 1) -- a key whose line takes no number never errors
	end)
	t.test("the Wurm banner counts down, shows HP, then the win", function()
		local r = rig()
		local boss = r.into.DuneUI.Boss
		r.now = 1800 * 10 + 70 -- a Wurm surfaced 10 s ago
		r.syncs.WurmSync({ phase = "erupt", hp = 30, max = 36 })
		t.expect(boss.Text.Text == "Mega-Wurm! 30/36 HP · 2:50", boss.Text.Text)
		r.syncs.WurmSync({ phase = "defeated", hp = 0, max = 36 })
		t.expect(boss.Text.Text == Rules.DUNE_TEXT.beaten and r.hud.beaten())
		r.now = 1800 * 10 + 30
		r.hud.tick()
		t.expect(boss.Text.Text == "The sand rumbles… 0:30", boss.Text.Text)
		r.now = 1800 * 10 + 300
		r.hud.tick()
		t.expect(boss.Text.Text == "Mega-Wurm in 25:00", boss.Text.Text)
	end)
	t.test("the Wurm roars once as each eruption starts, not on a join into one", function()
		local r = rig(1800 * 10 + 70) -- booted mid-eruption: the clock never turned for us
		r.syncs.WurmSync({ phase = "erupt", hp = 30, max = 36 })
		t.expect(r.roars == 0, "no roar on the banner's first sight of an eruption")
		r.now = 1800 * 10 + 300
		r.hud.tick() -- it dove back under
		r.now = 1800 * 11 + 30 -- rumbling again
		r.hud.tick()
		t.expect(r.roars == 0, "the rumble warns silently")
		r.now = 1800 * 11 + 60 -- surfacing now
		r.hud.tick()
		t.expect(r.roars == 1, "one bellow as it surfaces")
		r.hud.tick()
		r.hud.tick()
		t.expect(r.roars == 1, "and not again while it stays up")
	end)
	t.test("the notice line steps out after a few seconds", function()
		local r = rig()
		r.hud.say("hi")
		local notice = r.into.DuneUI.Notice
		t.expect(notice.Visible and notice.Text.Text == "hi")
		for _ = 1, 4 do
			r.hud.tick()
		end
		t.expect(not notice.Visible)
	end)
	-- Every screen the game can show: it is locked to landscape (shared/Orientation, 12-27).
	t.test("every dune slot fits every landscape screen, an 844-wide phone first", function()
		local findings = Fit.audit(Slots, require("../templates/simulator/src/shared/Orientation"))
		t.expect(#findings == 0, table.concat(findings, "; "))
		for _, name in { "duneBar", "duneNotice", "duneBoss", "duneBack", "duneTrain" } do
			t.expect(Slots[name] and Slots[name].dune, name)
		end
	end)
	t.test("the server runs the dune place only on its own place id", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		-- RushServer (#1756): the place-id guard and the Rush tick loop moved with the block.
		local rushSrc = fs.readFile("templates/simulator/src/server/RushServer.luau")
		local at = string.find(
			rushSrc,
			'game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")',
			1,
			true
		)
		t.expect(at ~= nil, "gated on the place id")
		t.expect(string.find(server, "require(script.Dune).start({", 1, true) ~= nil)
		local rush =
			"if not inDune then\n\t\ttask.spawn(function()\n\t\t\twhile true do\n\t\t\t\trush.tick"
		t.expect(string.find(rushSrc, rush, 1, true), "no Breeze Rush loop in the dune place")
		t.expect(
			string.find(server, "teleport = teleport,\n\t\tclock = os.clock", 1, true),
			"the shared hop"
		)
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		at = string.find(
			client,
			'game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")',
			1,
			true
		)
		local start = "require(script.DuneClient).start(player, remotes)"
		t.expect(at and string.find(client, start, at, true), "client")
		local dune = fs.readFile("templates/simulator/src/client/DuneClient.luau")
		t.expect(string.find(dune, "require(script.Parent.DuneHud).start({", 1, true), "its HUD")
		local icons = string.find(dune, "icons = require", 1, true)
		local art = string.find(dune, "iconArt = require", 1, true)
		t.expect(icons and art, "the real client wires the reward medallions")
		t.expect(
			string.find(dune, 'remotes:WaitForChild("DuneReady"):FireServer()', 1, true),
			"replay"
		)
		local reuse = 'local event = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")'
		t.expect(string.find(server, reuse, 1, true), "one EventQuestSync, reused")
	end)
	-- #1164: paper chips in the #1132 tokens, and the Wurm's chip doubles as its HP bar.
	t.test("the counter, notice and Wurm chip are outlined Theme chips with fixed text", function()
		local gui = rig().into.DuneUI
		for name, surface in { Spice = "accent", Notice = "paper", Boss = "ink" } do
			local c = gui[name]
			t.expect(c.BackgroundColor3 == roblox.Color3.fromHex(Theme.base[surface]), name)
			local edge = c:FindFirstChildOfClass("UIStroke")
			t.expect(edge and edge.Color == roblox.Color3.fromHex(Theme.base.ink), name)
			local words = c.Text
			t.expect(not words.TextScaled and words.TextSize >= 14, `{name}: fixed text`)
			local ink = roblox.Color3.fromHex(Theme.textOn(Theme.base, surface))
			t.expect(words.TextColor3 == ink, `{name} reads on its surface`)
		end
		t.expect(gui.Spice.Text.TextSize == Theme.size("number", true), "the hub's number role")
	end)
	t.test("the Wurm chip fills with the HP left only while it is up", function()
		local r = rig()
		local fill = r.into.DuneUI.Boss.Fill
		t.expect(not fill.Visible, "a timer chip while it sleeps")
		r.now = 1800 * 10 + 70
		r.syncs.WurmSync({ phase = "erupt", hp = 27, max = 36 })
		t.expect(fill.Visible and math.abs(fill.Size.X.Scale - 0.75) < 1e-6, "an HP bar")
		r.syncs.WurmSync({ phase = "defeated", hp = 0, max = 36 })
		t.expect(not fill.Visible, "gone once it is beaten")
	end)
	t.test("the rings combo, plate banner and x5 tag ride the boss chip", function()
		local r = rig()
		local boss = r.into.DuneUI.Boss
		t.expect(not boss.Rings.Visible and not boss.Plate.Visible, "dormant while it sleeps")
		r.now = 1800 * 10 + 70
		r.syncs.WurmSync({
			phase = "erupt",
			hp = 27,
			max = 36,
			rings = { { ring = 1, at = 18065 }, { ring = 3, at = 18069 } },
		})
		t.expect(boss.Rings.Visible, "the combo row while it's up")
		t.expect(boss.Rings.Text.Text == "Rings 2/3", "combo: " .. boss.Rings.Text.Text)
		t.expect(
			boss.Rings.Pip1.BackgroundTransparency == 0
				and boss.Rings.Pip2.BackgroundTransparency > 0,
			"pips count distinct rings"
		)
		t.expect(
			boss.Rings.Pip1.BackgroundColor3 ~= boss.Rings.Pip3.BackgroundColor3,
			"each pip shows its ring's colour"
		)
		t.expect(not boss.Plate.Visible, "two rings don't open the plate")
		r.syncs.WurmSync({
			phase = "erupt",
			hp = 27,
			max = 36,
			rings = { { ring = 1, at = 18065 }, { ring = 2, at = 18067 }, { ring = 3, at = 18069 } },
		})
		t.expect(boss.Plate.Visible, "three distinct rings open the plate")
		t.expect(boss.Plate.Text.Text == "PLATE OPEN · 4s", "banner: " .. boss.Plate.Text.Text)
		t.expect(
			math.abs(boss.Plate.Drain.Size.X.Scale - 0.8) < 1e-6,
			"the banner drains: " .. boss.Plate.Drain.Size.X.Scale
		)
		t.expect(boss.PlateHit.Visible and boss.PlateHit.Text == "×5", "the x5 tag")
		r.now = 1800 * 10 + 75 -- past the plate window
		r.hud.tick()
		t.expect(not boss.Plate.Visible and not boss.PlateHit.Visible, "the plate shuts")
	end)
	t.test("the damage-free bar and the end-card stars grade the team", function()
		local r = rig()
		local boss = r.into.DuneUI.Boss
		t.expect(not boss.Grade.Visible and not boss.End.Visible, "dormant while it sleeps")
		r.now = 1800 * 10 + 70
		r.syncs.WurmSync({ phase = "erupt", hp = 27, max = 36, players = 4, knocks = 2 })
		t.expect(boss.Grade.Visible, "the team bar while it's up")
		t.expect(
			math.abs(boss.Grade.Fill.Size.X.Scale - 0.75) < 1e-6,
			"2 knocks of 8 drains it: " .. boss.Grade.Fill.Size.X.Scale
		)
		local n1, n2 = boss.Grade.Notch1, boss.Grade.Notch2
		t.expect(
			n1
				and n2
				and math.abs(n1.Position.X.Scale - WurmFight.STARS[1]) < 1e-6
				and math.abs(n2.Position.X.Scale - WurmFight.STARS[2]) < 1e-6,
			"notches at the star lines"
		)
		r.syncs.WurmSync({ phase = "defeated", hp = 0, max = 36, players = 4, knocks = 2 })
		t.expect(boss.End.Visible, "the end card on defeat")
		t.expect(boss.End.Star3.TextTransparency == 0, "3 stars: bar left .75 ≥ .66")
		t.expect(boss.End.Text.Text == "Team: 2 knocks", "knocks: " .. boss.End.Text.Text)
		r.syncs.WurmSync({ phase = "defeated", hp = 0, max = 36, players = 4, knocks = 6 })
		t.expect(
			boss.End.Star1.TextTransparency == 0 and boss.End.Star3.TextTransparency > 0,
			"6 knocks: 1 star"
		)
	end)
	t.test("Back asks once before the hop, then forgets after a few seconds", function()
		local r = rig()
		local back = r.into.DuneUI.Back
		r.taps.Back()
		t.expect(#r.fired == 0 and back.Text == Rules.DUNE_TEXT.backSure, "a confirm, no hop")
		for _ = 1, 3 do
			r.hud.tick()
		end
		t.expect(back.Text == Rules.DUNE_TEXT.backShort, "it disarms")
		r.taps.Back()
		r.taps.Back()
		t.expect(table.concat(r.fired, ",") == "DuneBack", "two taps hop")
	end)
	t.test("Train and Back are token pills; menus are the hub's kites when given", function()
		local r = rig()
		local gui = r.into.DuneUI
		for name, surface in { Train = "accent", Back = "skyDeep" } do
			local b = gui[name]
			t.expect(b.BackgroundColor3 == roblox.Color3.fromHex(Theme.base[surface]), name)
			t.expect(not b.TextScaled and b:FindFirstChildOfClass("UIStroke"), name)
		end
		local made = {}
		r.hud.menu("ShopButton", Slots.duneShop, "Shop", function()
			made.tapped = true
		end)
		t.expect(gui.ShopButton:IsA("TextButton") and gui.ShopButton.Text == "Shop", "a pill")
		local kited = DuneHud.start({
			rules = Rules,
			slots = Slots,
			rbx = roblox,
			theme = Theme,
			remotes = {
				WaitForChild = function()
					return { OnClientEvent = { Connect = function() end } }
				end,
			},
			into = roblox.Instance.new("Folder"),
			balance = function()
				return 0
			end,
			event = Rules.eventView(require("../games/kite-rush/Config"), "dune").event,
			now = function()
				return 0
			end,
			onBalance = function() end,
			bind = function() end,
			fit = function() end,
			keys = function() end,
			kite = function(name, label)
				local wrap, b = roblox.Instance.new("Frame"), roblox.Instance.new("TextButton")
				b.Text, b.Parent, made.kite = label, wrap, name
				return wrap, b
			end,
		})
		kited.menu("QuestsButton", Slots.duneQuests, "Quests", function() end)
		local wrap = kited.gui.QuestsButton
		t.expect(made.kite == "QuestsButton" and wrap:IsA("Frame") and wrap.Button.Text == "Quests")
	end)
	t.test("the first surfacing says how to hurt it, once, and points at a thermal", function()
		local r = rig()
		local notice = r.into.DuneUI.Notice
		r.now = 1800 * 10 + 70 -- it surfaced 10 s ago
		r.syncs.WurmSync({ phase = "erupt", hp = 36, max = 36 })
		t.expect(notice.Visible and notice.Text.Text == Rules.DUNE_TEXT.wurmHow and r.pointed == 1)
		for _ = 1, 6 do
			r.hud.tick()
		end
		t.expect(notice.Visible, "it stays up long enough to read")
		r.syncs.WurmSync({ phase = "erupt", hp = 30, max = 36 })
		t.expect(r.pointed == 1, "once a session")
		for _ = 1, 5 do
			r.hud.tick()
		end
		t.expect(not notice.Visible, "then steps out")
	end)
	t.test("a ring pass that costs it HP fires the hit feedback with the HP lost", function()
		local r = rig()
		r.now = 1800 * 10 + 70
		r.syncs.WurmSync({ phase = "erupt", hp = 36, max = 36 })
		t.expect(#r.hits == 0, "surfacing is no hit")
		r.syncs.WurmSync({ phase = "erupt", hp = 35, max = 36 })
		r.syncs.WurmSync({ phase = "erupt", hp = 35, max = 36 })
		t.expect(#r.hits == 1 and r.hits[1] == 1, "one hit of 1")
		r.syncs.WurmSync({ phase = "defeated", hp = 0, max = 36 })
		t.expect(#r.hits == 1, "the kill's outcome is not a ring hit")
	end)
end
