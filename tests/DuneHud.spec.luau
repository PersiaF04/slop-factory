-- The dune place's HUD (#1017): every slot fits every screen, a 390-wide phone first, the
-- balance mirrors leaderstats, Train and Back only send intents, the notice steps out, and
-- the dune place takes over only where publish.eventPlaceIds.dune names it.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local DuneHud = require("../templates/simulator/src/client/DuneHud")
local Fit = require("../packages/framework/src/device/Fit")
local Rules = require("../templates/simulator/src/shared/Rules")
local Slots = require("../templates/simulator/src/shared/Slots")

local function rig()
	local r = { fired = {}, taps = {}, spice = 1234, into = roblox.Instance.new("Folder") }
	r.syncs, r.now, r.keys = {}, 0, {}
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
		slots = Slots,
		rbx = roblox,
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
	})
	return r
end

return function(t)
	t.test("the balance mirrors leaderstats and the buttons send intents", function()
		local r = rig()
		local gui = r.into:FindFirstChild("DuneUI")
		t.expect(gui.Spice.Text == string.format(Rules.DUNE_TEXT.spice, "1.2K"), gui.Spice.Text)
		r.spice = 50000
		r.changed()
		t.expect(gui.Spice.Text == string.format(Rules.DUNE_TEXT.spice, "50.0K"), gui.Spice.Text)
		t.expect(
			gui.Train.Text == Rules.DUNE_TEXT.train and gui.Back.Text == Rules.DUNE_TEXT.backShort
		)
		r.taps.Train()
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
	t.test("DuneSync lands thermal and chest pay on the notice line", function()
		local r = rig()
		r.syncs.DuneSync("thermal", 50)
		t.expect(r.into.DuneUI.Notice.Text == string.format(Rules.DUNE_TEXT.thermal, 50))
		r.syncs.DuneSync("chest", 250)
		t.expect(r.into.DuneUI.Notice.Text == "Mesa chest! +250 Spice")
		r.syncs.DuneSync("back", 1) -- a key whose line takes no number never errors
	end)
	t.test("the Wurm banner counts down, shows HP, then the win", function()
		local r = rig()
		local boss = r.into.DuneUI.Boss
		r.now = 1800 * 10 + 70 -- a Wurm surfaced 10 s ago
		r.syncs.WurmSync({ phase = "erupt", hp = 30, max = 36 })
		t.expect(boss.Text == "Mega-Wurm! 30/36 HP · 2:50", boss.Text)
		r.syncs.WurmSync({ phase = "defeated", hp = 0, max = 36 })
		t.expect(boss.Text == Rules.DUNE_TEXT.beaten and r.hud.beaten())
		r.now = 1800 * 10 + 30
		r.hud.tick()
		t.expect(boss.Text == "The sand rumbles… 0:30", boss.Text)
		r.now = 1800 * 10 + 300
		r.hud.tick()
		t.expect(boss.Text == "Mega-Wurm in 25:00", boss.Text)
	end)
	t.test("the notice line steps out after a few seconds", function()
		local r = rig()
		r.hud.say("hi")
		local notice = r.into.DuneUI.Notice
		t.expect(notice.Visible and notice.Text == "hi")
		for _ = 1, 4 do
			r.hud.tick()
		end
		t.expect(not notice.Visible)
	end)
	t.test("every dune slot fits every screen, a 390-wide phone first", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
		for _, name in { "duneBar", "duneNotice", "duneBoss", "duneBack", "duneTrain" } do
			t.expect(Slots[name] and Slots[name].dune, name)
		end
	end)
	t.test("the server runs the dune place only on its own place id", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local at = string.find(
			server,
			'game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")',
			1,
			true
		)
		t.expect(at ~= nil, "gated on the place id")
		t.expect(string.find(server, "require(script.Dune).start({", at, true) ~= nil)
		local rush =
			"if not inDune then\n\ttask.spawn(function()\n\t\twhile true do\n\t\t\trush.tick"
		t.expect(string.find(server, rush, 1, true), "no Breeze Rush loop in the dune place")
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
		local start = "local hud = require(script.DuneClient).start(player, remotes)"
		t.expect(at and string.find(client, start, at, true), "client")
		local dune = fs.readFile("templates/simulator/src/client/DuneClient.luau")
		t.expect(string.find(dune, "require(script.Parent.DuneHud).start({", 1, true), "its HUD")
		t.expect(
			string.find(dune, 'remotes:WaitForChild("DuneReady"):FireServer()', 1, true),
			"replay"
		)
		local reuse = 'local event = remotes:FindFirstChild(name) or Instance.new("RemoteEvent")'
		t.expect(string.find(server, reuse, 1, true), "one EventQuestSync, reused")
	end)
end
