local Odds = require("../packages/framework/src/Odds")
local Style = require("../packages/framework/src/Style")
local Config = require("../templates/rng/src/shared/Config")
local Rules = require("../templates/rng/src/shared/Rules")

return function(t)
	t.test("chance follows the luck-boosted weights and sums to 1", function()
		local weights = Odds.weights(Config.collection.rarities, 1)
		t.expect(math.abs(Rules.chance(weights, "Mythic") - 5 / 1000) < 1e-12)
		local sum = 0
		for _, rarity in Config.collection.rarities do
			sum += Rules.chance(weights, rarity.name)
		end
		t.expect(math.abs(sum - 1) < 1e-9)
		local lucky = Odds.weights(Config.collection.rarities, 2)
		t.expect(Rules.chance(lucky, "Mythic") > Rules.chance(weights, "Mythic"), "luck raises it")
	end)

	t.test("anime shows a title card for a Mythic roll, classic only past 1 in 1000", function()
		local chance = Rules.chance(Odds.weights(Config.collection.rarities, 1), "Mythic")
		t.expect(Style.showsTitleCard(Style.forAudience("anime", Config.audience), chance))
		t.expect(not Style.showsTitleCard(Style.forAudience(Config.style, Config.audience), chance))
		local common = Rules.chance(Odds.weights(Config.collection.rarities, 1), "Common")
		t.expect(not Style.showsTitleCard(Style.forAudience("anime", nil), common))
	end)
end
