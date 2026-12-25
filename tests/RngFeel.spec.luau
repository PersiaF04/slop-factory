local Config = require("../templates/rng/src/shared/Config")
local GameFeel = require("./GameFeel")
local Rules = require("../templates/rng/src/shared/Rules")

return function(t)
	t.test("pity-tier and rarer rolls are a wow, first finds pop, near-miss duds wobble", function()
		local near = Config.pity.after * Rules.NEAR_MISS
		t.expect(Rules.rollFeel(Config, "Epic", false, 0) == "wow", "the pity tier is a wow")
		t.expect(Rules.rollFeel(Config, "Mythic", true, 0) == "wow")
		t.expect(Rules.rollFeel(Config, "Rare", false, 0) == "tap", "a repeat Rare is a tap")
		t.expect(Rules.rollFeel(Config, "Common", true, near) == "reward", "a find beats a dud")
		t.expect(
			Rules.rollFeel(Config, "Common", false, near) == "fail",
			"so close: pity nearly full"
		)
		t.expect(Rules.rollFeel(Config, "Uncommon", false, near - 1) == "tap")
	end)

	t.test("the first wow is never further than the pity guarantee", function()
		-- pity.after dry rolls force the pity rarity, and that rarity reads as a wow.
		t.expect(Rules.rollFeel(Config, Config.pity.rarity, false, Config.pity.after) == "wow")
	end)

	t.test("the rng client answers every server-confirmed roll with Feedback", function()
		local gaps = GameFeel.missing(GameFeel.client("rng"), { "Roll" })
		t.expect(#gaps == 0, table.concat(gaps, ", "))
	end)
end
