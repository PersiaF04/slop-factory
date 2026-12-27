-- Critter Index slot looks (#1177): silhouettes for undiscovered critters, rarity frames, and a
-- ribbon ink that always reads on its rarity colour (the word is there, never colour alone).
local Config = require("../games/kite-rush/Config")
local CritterSlot = require("../templates/simulator/src/client/ui/CritterSlot")
local RewardFx = require("../packages/framework/src/RewardFx")
local Theme = require("../templates/simulator/src/shared/Theme")

local function entry(found: boolean, count: number): any
	return { id = "gale_moth", name = "gale Moth", rarity = "Rare", found = found, count = count }
end

return function(t)
	local rare = RewardFx.rarityColour(Config.collection.rarities, "Rare")

	t.test("an undiscovered critter is an ink silhouette with no name", function()
		local look = CritterSlot.look(Theme, entry(false, 0), rare, "???")
		t.expect(look.disc == Theme.base.ink and look.mark == "?" and look.name == "???", look.name)
		t.expect(look.frame == rare, "the rarity frame shows even before it is found")
		t.expect(Theme.contrast(look.markInk, look.disc) >= 4.5, "the ? reads on the ink")
		t.expect(look.count == "", "no duplicate tag")
	end)

	t.test("a found critter shows its name, initial and a tinted portrait", function()
		local look = CritterSlot.look(Theme, entry(true, 3), rare, "???")
		t.expect(look.name == "gale Moth" and look.mark == "G", look.mark)
		t.expect(look.ring == rare and look.disc ~= Theme.base.ink, "rarity ring, tinted disc")
		t.expect(Theme.contrast(look.markInk, look.disc) >= 3, "the initial reads on its disc")
		t.expect(look.count == "x3", look.count)
		t.expect(CritterSlot.look(Theme, entry(true, 1), rare, "?").count == "", "one is no tag")
	end)

	t.test("every rarity's ribbon text reads at 4.5:1 or better", function()
		for _, r in Config.collection.rarities do
			local hex = RewardFx.rarityColour(Config.collection.rarities, r.name)
			local look = CritterSlot.look(Theme, entry(true, 1), hex, "???")
			t.expect(Theme.contrast(look.ribbonInk, hex) >= 4.5, `{r.name} on {hex}`)
		end
	end)
end
