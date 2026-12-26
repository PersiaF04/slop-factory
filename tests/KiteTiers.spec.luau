-- KiteTiers (#852): the Kite Road card's shared table — tiers ascend with level, name, perk
-- and an ability line; each named mesh ships a model the card can preview.
local fs = require("@lune/fs")

local KiteTiers = require("../games/kite-rush/shared/KiteTiers")

return function(t)
	t.test("tiers climb, rows are complete and named meshes exist", function()
		local last = -1
		for i, tier in KiteTiers.TIERS do
			t.expect(tier.at > last, `tier {i} starts after the one before`)
			t.expect(#tier.name > 0 and #tier.perk > 0, `tier {i} names its perk`)
			t.expect(#KiteTiers.abilityText(i) > 0, `tier {i} describes its ability`)
			if tier.mesh then
				local path = `games/kite-rush/assets/KiteMeshes/{tier.mesh}.model.json`
				t.expect(fs.isFile(path), `{tier.mesh} has no KiteMeshes model`)
			end
			last = tier.at
		end
	end)

	t.test("tierFor and perksFor stack earlier abilities", function()
		local tier, index = KiteTiers.tierFor(20)
		t.expect(tier.name == "Flying Whale" and index == 5, "level 20 flies the whale")
		local p = KiteTiers.perksFor(index)
		t.expect(
			p.speed == 1.25 and p.jumps == 2 and p.glide and p.jump == 1.6,
			"earlier perks kept"
		)
	end)
end
