-- Critter Defence wiring (#1611 Part 2d): the uid's tower row comes from the save, not
-- the client — species key, plate level and the collection rarity bonus.
local DefenceServer = require("../templates/simulator/src/server/DefenceServer")

local COLLECTION = { byId = { gale_moth = { bonus = 0.5 }, duck = { bonus = 0.1 } } }

return function(t)
	t.test("a tower species resolves its key, level and bonus", function()
		local id, level, bonus = DefenceServer.critter({ id = "gale_moth" }, COLLECTION)
		t.expect(id == "gale_moth" and level == 1 and bonus == 0.5, "base critter")
		local item = { id = "thunder_ray", power = 0.9, form = "golden", enchant = "zip" }
		id, level, bonus = DefenceServer.critter(item, COLLECTION)
		t.expect(id == "thunder_ray" and level == 3 and bonus == 0.9, "fused + enchanted")
	end)
	t.test("non-tower species and empty items resolve to nil", function()
		local id = DefenceServer.critter({ id = "duck" }, COLLECTION)
		t.expect(id == nil, "a duck holds no tower")
		t.expect(DefenceServer.critter(nil, COLLECTION) == nil, "no item")
	end)
end
