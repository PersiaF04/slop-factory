-- PerkPanel (#1179): the perk tree's mount. init.client only requires and mounts it (the
-- #1157 register limit); the panel never waits on BuyPerk (a place without the tree must
-- still load), repaints on the server's Perk_<id> attributes and the balance, and builds
-- nothing when the spec has no perkTree.
local fs = require("@lune/fs")

local CLIENT = "templates/simulator/src/client/"

return function(t)
	t.test("init.client mounts the panel once and wires nothing itself", function()
		local client = fs.readFile(CLIENT .. "init.client.luau")
		local _, mounts = string.gsub(client, "require%(script%.ui%.PerkPanel%)%.mount%(env, ", "")
		t.expect(mounts == 1, `{mounts} mounts`)
		for _, name in { "PerkTreeView", "PerkTip", "BuyPerk", "Perk_" } do
			t.expect(not string.find(client, name, 1, true), `init.client names {name}`)
		end
	end)

	t.test("the panel asks without waiting and repaints on the server's levels", function()
		local panel = fs.readFile(CLIENT .. "ui/PerkPanel.luau")
		t.expect(string.find(panel, 'FindFirstChild("BuyPerk")', 1, true), "found at tap time")
		t.expect(not string.find(panel, 'WaitForChild("BuyPerk")', 1, true), "never waits on it")
		t.expect(string.find(panel, "AttributeChanged", 1, true), "Perk_<id> repaints")
		t.expect(string.find(panel, "if not tree then", 1, true), "no perkTree, no panel")
	end)
end
