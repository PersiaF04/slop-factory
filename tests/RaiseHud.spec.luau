-- The raise HUD (#733): every slot fits phone, tablet and console, and every committed raise
-- game's care stats, items and store entries fit the slot stacks the client places them in.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Rules = require("../templates/raise/src/shared/Rules")
local Slots = require("../templates/raise/src/shared/Slots")

return function(t)
	t.test("HUD slots fit phone, tablet and console", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
		for _, name in Rules.MENU_ORDER do
			t.expect(type(Rules.MENU[name]) == "string", `no menu label for {name}`)
		end
		for _, name in { "phone", "tablet" } do
			local screen = Fit.SCREENS[name]
			local area = Layout.safeArea(screen.viewport, screen.topLeft, screen.bottomRight)
			local tall = Fit.rect(Slots.panel, area).height * (1 / Slots.panel.rows - 0.02)
			t.expect(tall >= Layout.MIN_TOUCH, `{name} panel rows are {math.floor(tall)} tall`)
		end
	end)

	t.test("every panel opens from the menu, starts closed and is kept one at a time", function()
		local client = fs.readFile("templates/raise/src/client/init.client.luau")
		for _, panel in { "AccessibilityPanel", "StreakPanel", "LeaderboardPanel" } do
			local call = string.match(client, `{panel}%.mount%(([^\n]*)`)
			local hosted = call
				and (string.find(call, "menu = true") or string.find(call, "host%)"))
			t.expect(hosted, `{panel} mounts without menu = true`)
		end
		t.expect(string.find(client, "Panels.exclusive(roots", 1, true), "Panels.exclusive")
		t.expect(not string.find(client, "Visible = true", 1, true), "nothing opens itself")
		t.expect(string.find(client, "Topbar.mount(", 1, true), "panels open from the top bar")
		local dot = 'Cues.dot(`daily:{today}`, "menu:daily")'
		t.expect(string.find(client, dot, 1, true), "a waiting daily reward is a dot")
	end)

	for _, slug in fs.readDir("games") do
		local spec = `games/{slug}/spec.yaml`
		if not fs.isFile(spec) or serde.decode("yaml", fs.readFile(spec)).template ~= "raise" then
			continue
		end
		t.test(`{slug}: stats, items and store fit their slot stacks`, function()
			local config = luau.load(fs.readFile(`games/{slug}/Config.luau`))()
			local stats = 0
			for _ in config.care.decay do
				stats += 1
			end
			local m = config.monetization
			local store = #m.passes + #m.products
			t.expect(stats <= Slots.bars.count, `{stats} care stats`)
			t.expect(#config.items <= Slots.items.count, `{#config.items} items`)
			t.expect(store <= Slots.panel.rows, `{store} shop entries`)
			t.expect(#config.accessories <= Slots.panel.rows, "wardrobe rows")
		end)
	end
end
