-- Rpg HUD panels (#735, after #722): framework panels open from the HUD menu, every panel
-- starts closed and only one opens at a time, and return hooks are toasts or a badge.
local fs = require("@lune/fs")

local CLIENT = "templates/rpg/src/client/init.client.luau"

return function(t)
	local source = fs.readFile(CLIENT)
	local function has(text: string): boolean
		return string.find(source, text, 1, true) ~= nil
	end

	t.test("streak, settings and ranks panels mount with host.menu", function()
		t.expect(has("AccessibilityPanel.mount(remotes, nil, { gui = gui, menu = true })"))
		t.expect(has("StreakPanel.mount(remotes, nil, { gui = gui, menu = true })"))
		t.expect(has("{ gui = gui, cas = ContextActionService, menu = true }"))
	end)

	t.test("the menu is in the top bar, not on the HUD", function()
		t.expect(has("Topbar.mount(") and has("require(ReplicatedStorage.Vendor.TopbarPlus),"))
		local project = fs.readFile("templates/rpg/default.project.json")
		t.expect(string.find(project, '"TopbarPlus"', 1, true), "the template maps TopbarPlus")
	end)

	t.test("every panel is in the exclusive set and has a menu entry", function()
		local roots = string.match(source, "local roots: [^\n]*\n(.-)\n}")
		t.expect(roots and has("Panels.exclusive(roots,"), "Panels.exclusive over roots")
		local panels = 0
		for name in string.gmatch(roots or "", "(%w+) = ") do
			panels += 1
			t.expect(name == "board" or has(`"{name}",`), `{name} has no menu button`)
		end
		local made = select(2, string.gsub(source, "= panel%(", ""))
		t.expect(panels == made + 4, `{made} own panels plus odds, daily, settings, ranks`)
	end)

	t.test("no blocking join panel: rested XP and the daily result are toasts", function()
		t.expect(not has("join.Visible = true"), "the join calendar panel is gone")
		t.expect(has("notice(Hud.welcome(banked))") and has("notice(Hooks.dailyText("))
		t.expect(
			has("streakPanel.root.Visible = false"),
			"a claim closes Daily, so its toast shows"
		)
		t.expect(has('Cues.dot(`daily:{today}`, "daily")'), "a waiting claim is a notice")
		-- Icon notices have ids of their own (#802 review): one per drop, one per level.
		t.expect(has('Cues.dot(`bag:{session.drops}`, "bag")'), "a notice per drop")
		t.expect(has('Cues.dot(`stats:{player:GetAttribute("Level")}`, "stats")'))
		t.expect(not has("{ id = cue.id, kind = cue.kind"), "a mark's id is never an icon's")
	end)

	-- Devin Review on #803: a lapsed combo must give the meter back, and the framework panels,
	-- which place themselves over the notice slot, draw above it.
	t.test("a lapsed combo gives the meter back; framework panels draw over notices", function()
		local server = fs.readFile("templates/rpg/src/server/init.server.luau")
		t.expect(
			string.find(server, 'SetAttribute("ComboUntil"', 1, true),
			"the server sends the lapse"
		)
		t.expect(
			has('GetAttributeChangedSignal("ComboUntil")') and has("comboLabel.Visible = false")
		)
		for _, name in { "settingsPanel", "streakPanel", "ranksPanel" } do
			t.expect(has(`{name}.root.ZIndex = 5`), `{name} draws above the HUD`)
		end
	end)
end
