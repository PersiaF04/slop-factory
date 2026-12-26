-- The tame HUD (#736): every element sits at a Slots.luau slot that fits every Fit screen,
-- and every text slot is measured, so Fit checks it unclipped and apart from the rest.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Fit = require("../packages/framework/src/device/Fit")
local Slots = require("../templates/tame/src/shared/Slots")

return function(t)
	t.test("HUD slots fit every screen, text unclipped and apart", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
	end)

	t.test("every text slot is measured", function()
		for name, slot in Slots do
			local unmeasured = name == "meter" or name == "hint" -- a bar; OnboardingHint's own
			t.expect(unmeasured or slot.text, `{name} has no measured text`)
		end
	end)

	t.test("one bottom-row button per menu entry, Stop in the middle, labels unclipped", function()
		local Rules = require("../templates/tame/src/shared/Rules")
		t.expect(Slots.row.count == #Rules.MENU, `{Slots.row.count} row slots`)
		t.expect(table.find(Rules.MENU, "stop") == 3, "Stop sits in the middle")
		for _, id in Rules.MENU do
			local label = Rules.TEXT[id]
			t.expect(type(label) == "string" and #label <= Slots.row.text[1], `{id} label`)
		end
		t.expect(Slots.row.tap and Slots.row.pos[2] == 1, "the row sits at the bottom")
		local meterBottom = Slots.meter.pos[2]
		t.expect(meterBottom <= 1 - Slots.row.size[2], "the meter sits above the row")
	end)

	t.test("framework panels open from the top bar, one panel at a time", function()
		local client = fs.readFile("templates/tame/src/client/init.client.luau")
		for _, panel in { "AccessibilityPanel", "StreakPanel", "LeaderboardPanel" } do
			local call = string.match(client, `{panel}%.mount(%b())`)
			t.expect(
				call and string.find(call, "menu = true", 1, true),
				`{panel} draws its own button`
			)
		end
		t.expect(string.find(client, "Panels.exclusive(panels,", 1, true), "panels are exclusive")
		-- Their own toggle opens them: the leaderboard requests its scores there.
		t.expect(string.find(client, "open = mounted.toggle", 1, true), "opens by its toggle")
		t.expect(
			string.find(client, 'Cues.dot(`daily:{view.day}`, "menu:daily")', 1, true),
			"the daily claim is a badge"
		)
		local Rules = require("../templates/tame/src/shared/Rules")
		for _, id in { "settings", "daily", "board" } do
			t.expect(type(Rules.TEXT[id]) == "string", `no top-bar text for {id}`)
		end
		local project = serde.decode("json", fs.readFile("templates/tame/default.project.json"))
		t.expect(
			project.tree.ReplicatedStorage.Vendor.TopbarPlus,
			"the template vendors TopbarPlus"
		)
	end)

	t.test("open panels draw over the banners and the onboarding hint", function()
		local client = fs.readFile("templates/tame/src/client/init.client.luau")
		local z = tonumber(string.match(client, "local PANEL_Z = (%d+)"))
		t.expect(z and z > 1, "panels sit above the default ZIndex")
		t.expect(string.find(client, "ZIndex = PANEL_Z", 1, true), "menu panels")
		t.expect(
			string.find(client, "mounted.root.ZIndex = mounted.root, PANEL_Z", 1, true),
			"top bar"
		)
	end)
end
