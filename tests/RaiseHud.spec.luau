-- The raise HUD (#733): every slot fits phone, tablet and console, and every committed raise
-- game's care stats, items and store entries fit the slot stacks the client places them in.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local Fit = require("../packages/framework/src/device/Fit")
local Layout = require("../packages/framework/src/device/Layout")
local Rules = require("../templates/raise/src/shared/Rules")
local Slots = require("../templates/raise/src/shared/Slots")

-- Lines `text` takes when wrapped at word breaks into lines of at most `chars`, or nil when one
-- word alone is longer (mid-word wrapping).
local function lines(text: string, chars: number): number?
	local count, line = 0, -1
	for word in string.gmatch(text, "%S+") do
		if utf8.len(word) > chars then
			return nil
		end
		if line < 0 or line + 1 + utf8.len(word) > chars then
			count, line = count + 1, utf8.len(word)
		else
			line += 1 + utf8.len(word)
		end
	end
	return count
end
local function fits(slot: any, text: string): boolean
	local n = lines(text, slot.text[1])
	return n ~= nil and n <= slot.text[2]
end

local server = fs.readFile("templates/raise/src/server/init.server.luau")
local NEXT_GOAL = string.match(server, 'nextGoal = "([^"]+)"')

return function(t)
	t.test("every slot is measured and fits every screen without overlap or clipping", function()
		for name, slot in Slots do
			t.expect(slot.text ~= nil, `{name} declares no text budget`)
		end
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
		for _, name in Rules.MENU_ORDER do
			t.expect(type(Rules.MENU[name]) == "string", `no menu label for {name}`)
		end
		for _, name in Fit.ORDER do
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
		t.expect(string.find(client, "entry.root.ZIndex = 2", 1, true), "panels draw over the HUD")
		t.expect(string.find(client, "OnboardingHint.mount(gui, player), Slots.hint", 1, true))
		t.expect(string.find(client, "Topbar.mount(", 1, true), "panels open from the top bar")
		local dot = 'Cues.dot(`daily:{today}`, "menu:daily")'
		t.expect(string.find(client, dot, 1, true), "a waiting daily reward is a dot")
		-- TopbarPlus clears icon focus with ButtonB, and no two actions share a gamepad button.
		t.expect(not string.find(client, "ButtonB", 1, true), "ButtonB is bound")
		local seen = {}
		for pad in string.gmatch(client, '"?(Button[LRXY]%d?)"?') do
			t.expect(not seen[pad], `{pad} is bound twice`)
			seen[pad] = true
		end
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
			-- Every string the HUD shows fits its slot's text budget, at the longest it gets.
			local forms = {}
			for _, stage in config.stages do
				table.insert(forms, stage.name)
			end
			for _, branch in config.evolutions.branches do
				table.insert(forms, branch.name)
			end
			for _, form in forms do
				local header = `{form} · {config.coins}: 9999999 · Streak 999`
				t.expect(fits(Slots.header, header), header)
				t.expect(fits(Slots.goals, `{form}: 999 min`), form)
			end
			t.expect(fits(Slots.goals, config.lineage.name), config.lineage.name)
			t.expect(fits(Slots.goals, "Friends +15% each · Weekend +50%"), "bonuses")
			t.expect(fits(Slots.release, config.lineage.name), config.lineage.name)
			-- The onboarding hints the server sends (init.server.luau's steps and next goal).
			local hints = { `Give your creature a {config.items[1].name}`, NEXT_GOAL }
			for _, hint in hints do
				t.expect(fits(Slots.hint, hint), hint)
			end
			for _, item in config.items do
				t.expect(fits(Slots.goals, `{item.name} -> {item.stat} 100`), item.name)
				t.expect(fits(Slots.bars, `{item.stat} 100`), item.stat)
				for _, line in { item.name, tostring(item.cost), `+{item.amount} {item.stat}` } do
					t.expect(fits({ text = { Slots.items.text[1], 1 } }, line), line)
				end
			end
			for _, list in { m.passes, m.products } do
				for _, entry in list do
					t.expect(fits({ text = { Slots.panel.text[1], 1 } }, entry.name), entry.name)
				end
			end
			for _, accessory in config.accessories do
				local row = `{accessory.name} {accessory.cost} *`
				t.expect(fits({ text = { Slots.panel.text[1], 1 } }, row), row)
			end
		end)
	end
end
