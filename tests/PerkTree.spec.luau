-- The perk tree (#1179): the spec block's checks (node states, buys, bonuses and the drawn
-- layout follow in the rest of the series).
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Config = require("../games/kite-rush/Config")

return function(t)
	t.test("the shipped Kite Rush tree validates", function()
		local errors = PerkTree.validate(Config.perkTree, Config.currencies)
		t.expect(#errors == 0, table.concat(errors, "; "))
		t.expect(#PerkTree.nodes(Config) >= 6, "a real tree, not a stub")
	end)

	t.test("validate catches loops, duplicates, bad effects and currencies", function()
		local bad = {
			currency = "Robux",
			nodes = {
				{ id = "x", effect = "train", needs = { "y" } },
				{ id = "y", effect = "fly" },
				{ id = "y", effect = "train" },
			},
		}
		local errors = table.concat(PerkTree.validate(bad, { "Gems" }), "\n")
		t.expect(string.find(errors, "currency: unknown Robux", 1, true), errors)
		t.expect(string.find(errors, "nodes[1].needs: y is not an earlier node", 1, true), errors)
		t.expect(string.find(errors, "nodes[2].effect: unknown fly", 1, true), errors)
		t.expect(string.find(errors, "nodes[3].id: duplicate y", 1, true), errors)
	end)
end
