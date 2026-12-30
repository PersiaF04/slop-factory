-- The fighter HUD (#730): on join only the core loop shows. Every panel opens from its top-bar
-- menu, starts closed and closes the others; a waiting daily claim is a dot, not a panel.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Boot = require("./boot/Boot")
local Fit = require("../packages/framework/src/device/Fit")
local Signals = require("./boot/Signals")
local Rules = require("../templates/fighter/src/shared/Rules")
local Slots = require("../templates/fighter/src/shared/Slots")

-- The longest word: TextScaled wraps a name between words, never inside one.
local function longest(text: string): number
	local word = 0
	for each in string.gmatch(text, "%S+") do
		word = math.max(word, utf8.len(each) :: number)
	end
	return word
end

-- The sample config and every committed fighter game.
local function configs(): { [string]: any }
	local found = { template = require("../templates/fighter/src/shared/Config") }
	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if fs.isFile(spec) and serde.decode("yaml", fs.readFile(spec)).template == "fighter" then
			found[slug] = luau.load(fs.readFile(`games/{slug}/Config.luau`))()
		end
	end
	return found
end

return function(t)
	local client = fs.readFile("templates/fighter/src/client/init.client.luau")

	t.test("every panel mounts for the host's menu and only one opens at a time", function()
		t.expect(string.find(client, "menu = true", 1, true), "panels draw no buttons of their own")
		for _, panel in { "AccessibilityPanel", "StreakPanel", "LeaderboardPanel" } do
			local _, mounts = string.gsub(client, `{panel}%.mount%(`, "")
			local _, hosted = string.gsub(client, `{panel}%.mount%([^\n]*, host%)`, "")
			hosted += select(2, string.gsub(client, `{panel}%.mount%([^\n]*menu = true }%)`, ""))
			t.expect(mounts == 1 and hosted == 1, `{panel} mounts once, on the menu host`)
		end
		t.expect(string.find(client, "Panels.exclusive(roots,", 1, true), "one open at a time")
		t.expect(string.find(client, "local open = panels[id].toggle", 1, true), "own toggles")
		-- The panels' shortcuts would take Y, L1 and X from training and the Hotbar (#765).
		t.expect(string.find(client, "local host = { gui = gui, menu = true }", 1, true))
		t.expect(not string.find(client, "board.Visible = true", 1, true), "the board starts shut")
	end)

	t.test("each menu has a label and the daily claim is a dot on its icon", function()
		for _, id in { "board", "daily", "settings", "ranks" } do
			t.expect(type(Rules.MENU_TEXT[id]) == "string", `no label for {id}`)
		end
		t.expect(string.find(client, 'Cues.dot(`daily:{today}`, "menu:daily")', 1, true))
		-- TopbarPlus highlights its icons on DPadUp, so no HUD action may bind it.
		t.expect(not string.find(client, "KeyCode.DPadUp", 1, true), "DPadUp is the menu's")
	end)

	t.test("HUD slots fit every screen with no overlap, clipping or small tap targets", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
		t.expect(Slots.hotbar.count + Slots.hotbarLow.count == 6, "a slot per Hotbar button")
	end)

	t.test("every spec name fits its slot's text budget", function()
		for slug, config in configs() do
			local names = { train = config.stats, transform = { config.transformation.name } }
			names.ascend, names.hotbar, names.gear, names.store =
				{ config.ascension.name }, {}, {}, {}
			for _, technique in config.techniques do
				table.insert(names.hotbar, technique.name)
			end
			for _, piece in config.gear do
				table.insert(names.gear, piece.name)
			end
			for _, kind in { "passes", "products" } do
				for _, item in config.monetization[kind] do
					table.insert(names.store, item.name)
				end
			end
			for key, list in names do
				local budget = Slots[key].text
				for _, name in list do
					-- The gear button gives its name one line and its cost the next.
					local whole = budget[2] == 1 or key == "gear"
					local chars = if whole then utf8.len(name) :: number else longest(name)
					t.expect(chars <= budget[1], `{slug}: "{name}" is over {budget[1]} for {key}`)
				end
			end
		end
	end)

	-- action() lays out the button's shadow wrap, so a sync's show or hide must land on it.
	t.test("a sync shows Ascend and hides the gear button with their shadow wraps", function()
		local loader, scheduler = Boot.client("templates/fighter/default.project.json")
		local Config = require("../templates/fighter/src/shared/Config")
		local data = Rules.defaults(Config)
		for _, stat in Config.stats do
			data.stats[stat] = 1e6 -- every milestone met: Ascend is the next goal
		end
		data.gear = #Config.gear -- all gear owned
		local wraps = {}
		for _, b in loader.game:GetService("Players").LocalPlayer.PlayerGui:GetDescendants() do
			if b:IsA("TextButton") then
				wraps[b.Text] = b.Parent
			end
		end
		local sync = loader.game:FindFirstChild("FighterSync", true)
		Signals.get(sync, "OnClientEvent"):Fire(Rules.view(Config, data))
		scheduler.flush()
		t.expect(#scheduler.errors == 0, table.concat(scheduler.errors, "\n\n"))
		t.expect(wraps[Config.ascension.name].Visible, "the Ascend wrap shows")
		t.expect(not wraps[Config.gear[1].name].Visible, "the gear wrap hides once all is owned")
	end)
end
