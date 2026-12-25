-- The fighter HUD (#730): on join only the core loop shows. Every panel opens from its top-bar
-- menu, starts closed and closes the others; a waiting daily claim is a dot, not a panel.
local fs = require("@lune/fs")
local Rules = require("../templates/fighter/src/shared/Rules")

return function(t)
	local client = fs.readFile("templates/fighter/src/client/init.client.luau")

	t.test("every panel mounts for the host's menu and only one opens at a time", function()
		t.expect(string.find(client, "menu = true", 1, true), "panels draw no buttons of their own")
		for _, panel in { "AccessibilityPanel", "StreakPanel", "LeaderboardPanel" } do
			local _, mounts = string.gsub(client, `{panel}%.mount%(`, "")
			local _, hosted = string.gsub(client, `{panel}%.mount%([^\n]*, host%)`, "")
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
	end)
end
