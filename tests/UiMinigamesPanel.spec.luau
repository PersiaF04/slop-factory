-- UiMinigamesPanel (#1562): the Play card's grid. One bright card per listed minigame with its
-- icon, name, pitch and chip; Go names only the id; a later sync re-chips without rebuilding.
local Config = require("../games/kite-rush/Config")
local List = require("../templates/simulator/src/shared/MinigameList")
local Panel = require("../templates/simulator/src/client/ui/MinigamesPanel")
local roblox = require("@lune/roblox") :: any
local function rig()
	local taps, sent = {}, {}
	local panel = Panel.new({ rbx = roblox }, {
		list = List,
		config = Config,
		icon = function(name)
			taps[`icon:{name}`] = true
			return roblox.Instance.new("Frame")
		end,
		go = function(id)
			table.insert(sent, id)
		end,
		tap = function(button, fn)
			taps[button.Parent.Name] = fn
		end,
		font = roblox.Font.fromEnum(roblox.Enum.Font.FredokaOne),
	})
	return panel, taps, sent
end

return function(t)
	local now, live = Config.event.starts + 7300, { placeId = Config.publish.livePlaceId }
	t.test("a card per listed minigame: icon, name, pitch, chip and a big Go", function()
		local panel, taps = rig()
		panel.sync(now, live)
		for i, entry in List.list(Config, now, live) do
			local card = panel.root:FindFirstChild(entry.id)
			t.expect(card and card.Visible and card.LayoutOrder == i, entry.id)
			t.expect(card.Title.Text == entry.name and card.Pitch.Text == entry.pitch, entry.id)
			t.expect(
				card.Chip.Label.Text == entry.chip and taps[`icon:{Panel.ICONS[entry.id]}`],
				entry.id
			)
			t.expect(card.Go.Size.Y.Offset >= 44 and card.Go.Label.Text == List.TEXT.go, "big Go")
		end
	end)
	t.test("Go sends only the id; a later sync re-chips the same cards", function()
		local panel, taps, sent = rig()
		panel.sync(now)
		local rings = panel.root.rings
		taps.rings()
		t.expect(#sent == 1 and sent[1] == "rings", tostring(sent[1]))
		panel.sync(now + 25)
		t.expect(panel.root.rings == rings and rings.Chip.Label.Text == List.TEXT.open, "re-chip")
	end)
	t.test("flat bright cards: no shadows, no grey, white text in a thin ink outline", function()
		local panel = rig()
		panel.sync(now)
		for _, item in panel.root:GetDescendants() do
			local stroke = item:FindFirstChildOfClass("UIStroke")
			t.expect(not string.find(item.Name, "Shadow"), item:GetFullName())
			if item:IsA("TextLabel") then
				t.expect(
					item.TextColor3 == roblox.Color3.new(1, 1, 1) and stroke.Thickness <= 1.5,
					item.Name
				)
			elseif item:IsA("Frame") and item.Parent == panel.root then
				local c = item.BackgroundColor3
				t.expect(math.max(c.R, c.G, c.B) - math.min(c.R, c.G, c.B) > 0.3, `{item.Name} hue`)
			end
		end
	end)
	t.test("every minigame has a drawn icon; the top bar's Play opens the mounted card", function()
		local Icons = require("../templates/simulator/src/shared/Icons")
		for _, row in List.TEXT.rows do
			t.expect(Icons.ART[Panel.ICONS[row[1]] or ""] ~= nil, `{row[1]} icon`)
		end
		local Rules = require("../templates/simulator/src/shared/Rules")
		local client =
			require("@lune/fs").readFile("templates/simulator/src/client/init.client.luau")
		t.expect(type(Rules.MENU_TEXT.play) == "string", "a Play label in the string table")
		t.expect(
			string.find(client, 'id = "menu:play",\n%s*label = Rules.MENU_TEXT.play') ~= nil,
			"menu"
		)
		t.expect(string.find(client, 'Panels.toggle(roots, "play")', 1, true) ~= nil, "toggles it")
		t.expect(
			string.find(client, "ui.MinigamesPanel).mount(env, { card = card", 1, true) ~= nil,
			"mount"
		)
	end)
	t.test("a later list hides dropped cards and reorders the rest, reusing each card", function()
		local panel = rig()
		panel.sync(now, live)
		local hurricane = panel.root.hurricane
		panel.sync(Config.events[1].ends + 10, live) -- the raid and the dune are over
		t.expect(not panel.root.raid.Visible and not panel.root.dune.Visible, "dropped")
		t.expect(panel.root.hurricane == hurricane and hurricane.LayoutOrder == 10, "reordered")
		t.expect(panel.root.afk.Visible and panel.root.afk.LayoutOrder == 11, "afk moves up")
	end)
	t.test("mount: Go fires and closes, closed places stay, chips tick while open", function()
		local card, body = roblox.Instance.new("Frame"), roblox.Instance.new("ScrollingFrame")
		local fired, clock, tick, taps = {}, Config.events[1].starts - 90, nil, {}
		local panel = Panel.mount({ rbx = roblox }, { card = card, list = body }, {
			list = List,
			config = Config,
			icon = function()
				return roblox.Instance.new("Frame")
			end,
			font = roblox.Font.fromEnum(roblox.Enum.Font.FredokaOne),
			fire = function(id)
				return table.insert(fired, id) == nil
			end,
			now = function()
				return clock
			end,
			state = function()
				return live
			end,
			every = function(fn)
				tick = fn
			end,
			tap = function(button, fn)
				taps[button.Parent.Name] = fn
			end,
			resized = function(_, fn)
				fn(390) -- a portrait phone's width
			end,
		})
		local dune = panel.cards.dune
		t.expect(dune.card.Chip.Label.Text == "Opens in 1:30" and not dune.ready, "dune shut")
		card.Visible = true
		taps.dune() -- shut: nothing fires, the card stays
		t.expect(#fired == 0 and card.Visible, "a closed place stays put")
		taps.afk()
		t.expect(
			fired[1] == "afk" and card.Visible,
			"fired but the card stays: the GoReply answers it"
		)
		local afk = panel.cards.afk
		t.expect(afk.pending and afk.go.Label.Text == "…", "the Go pends, no silent tap")
		taps.afk() -- a second tap while pending does nothing
		t.expect(#fired == 1, "no double-fire")
		panel.replied({ ok = false, id = "afk", why = "cooldown", left = 3 })
		t.expect(not afk.pending and afk.go.Label.Text == List.TEXT.go and card.Visible)
		taps.afk() -- the refusal is answered; a retry pends again
		t.expect(#fired == 2 and afk.pending ~= nil, "retry pends")
		for _ = 1, 4 do -- four ticks with no reply clear it, so a lost reply can't stick
			panel.sync(clock, live)
		end
		t.expect(afk.pending == nil and afk.go.Label.Text == List.TEXT.go, "timeout clears")
		taps.afk()
		panel.replied({ ok = true, id = "afk" })
		t.expect(not card.Visible, "an ok reply folds the card")
		clock += 120
		tick() -- closed: no refresh
		t.expect(dune.card.Chip.Label.Text == "Opens in 1:30", "no tick while closed")
		card.Visible = true
		tick()
		t.expect(dune.card.Chip.Label.Text == List.TEXT.open and dune.ready, "ticks while open")
		t.expect(
			body:FindFirstChildOfClass("Frame").UIGridLayout.CellSize.X.Scale == 1,
			"one a row"
		)
	end)
end
