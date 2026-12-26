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
			p.speed == 1.25 and p.jumps == 2 and p.glide == 1.3 and p.jump == 1.6,
			"earlier perks kept"
		)
	end)

	t.test("every kite glides, and bigger kites glide further (#968)", function()
		local last = KiteTiers.glideFor(1)
		t.expect(last.speed > 0 and last.sink > 0, "the first kite glides")
		for i = 2, #KiteTiers.TIERS do
			local g = KiteTiers.glideFor(i)
			-- distance per stud of drop never shrinks as kites get bigger
			t.expect(g.speed / g.sink >= last.speed / last.sink - 0.01, `tier {i} glides no worse`)
			last = g
		end
	end)
end
