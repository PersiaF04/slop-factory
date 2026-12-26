-- Kite Road (#852): the shared tier table's ordering, unlock lookup and folded abilities.
local KiteTiers = require("../templates/simulator/src/shared/KiteTiers")

return function(t)
	t.test("tiers are ordered by level and each shows a name and a perk", function()
		local last = -1
		for _, tier in KiteTiers.list do
			t.expect(tier.at > last, `{tier.name} climbs past {last}`)
			t.expect(tier.name ~= nil and tier.perk ~= nil and tier.size > 0)
			last = tier.at
		end
		t.expect(#KiteTiers.list >= 10, "the road is worth scrolling")
	end)

	t.test("tierFor gives the highest tier the level has reached", function()
		local tier, index = KiteTiers.tierFor(0)
		t.expect(tier.name == "Paper Diamond" and index == 1, "level 0 flies the first kite")
		tier, index = KiteTiers.tierFor(14)
		t.expect(tier.name == "Sky Dragon" and index == 3, "14 sits under the duck's 15")
		tier, index = KiteTiers.tierFor(999)
		t.expect(index == #KiteTiers.list, "past the top the last tier holds")
	end)

	t.test("perksFor folds every earlier ability into the answer", function()
		local p = KiteTiers.perksFor(3) -- Sky Dragon: jumps 2
		t.expect(p.speed == 1.25 and p.jumps == 2 and not p.glide, "Box Kite's speed kept")
		p = KiteTiers.perksFor(#KiteTiers.list) -- the Sofa Rocket's all-time stack
		t.expect(p.speed == 2.3 and p.jumps == 7 and p.jump == 2.8 and p.glide)
	end)
end
