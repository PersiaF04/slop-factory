local Config = require("../templates/rng/src/shared/Config")
local GameFeel = require("./GameFeel")
local Rules = require("../templates/rng/src/shared/Rules")

return function(t)
	t.test("pity-tier and rarer rolls are a wow, first finds pop, near-miss duds wobble", function()
		local near = math.ceil(Config.pity.after * Rules.NEAR_MISS)
		t.expect(Rules.rollFeel(Config, "Epic", false, 0) == "wow", "the pity tier is a wow")
		t.expect(Rules.rollFeel(Config, "Mythic", true, 0) == "wow")
		t.expect(Rules.rollFeel(Config, "Rare", false, 0) == "tap", "a repeat Rare is a tap")
		t.expect(Rules.rollFeel(Config, "Common", true, near) == "reward", "a find beats a dud")
		t.expect(
			Rules.rollFeel(Config, "Common", false, near) == "fail",
			"so close: pity nearly full"
		)
		t.expect(Rules.rollFeel(Config, "Uncommon", false, near - 1) == "tap")
		t.expect(Rules.rollFeel(Config, "Uncommon", false, near + 1) == "tap", "once per window")
		t.expect(string.find(Rules.nearMiss(Config, near), "Epic or rarer in 12", 1, true) ~= nil)
	end)

	t.test("the first wow is never further than the pity guarantee", function()
		-- pity.after dry rolls force the pity rarity, and that rarity reads as a wow.
		t.expect(Rules.rollFeel(Config, Config.pity.rarity, false, Config.pity.after) == "wow")
	end)

	t.test("the rng client answers every server-confirmed roll with Feedback", function()
		local gaps = GameFeel.missing(GameFeel.client("rng"), { "Roll" })
		t.expect(#gaps == 0, table.concat(gaps, ", "))
	end)

	t.test("the HUD's short goal is always within the bar, at any pity and index state", function()
		local full = {}
		for _, item in Config.collection.collectibles do
			full[item.id] = 1
		end
		for _, index in { {}, { dust_mote = 1 }, full } do
			for dry = 0, Config.pity.after - 1 do
				local short, long, seconds = Rules.goals(Config, index, dry)
				t.expect(seconds > 0 and seconds <= Rules.GOAL_SECONDS, `{short}: {seconds} s`)
				t.expect(long ~= "", "a longer goal is always shown")
			end
		end
	end)
end
