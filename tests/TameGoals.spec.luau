local Config = require("../templates/tame/src/shared/Config")
local Goals = require("../templates/tame/src/shared/Goals")

return function(t)
	t.test("a new player is told to tame, then to set a follower", function()
		t.expect(Goals.short(Config, {}) == Goals.TEXT.first)
		t.expect(Goals.long(Config, {}) == "Bond 0/100 to open Ember Ridge")
		local roster = { c1 = { id = "puddle_newt", bond = 0 } }
		t.expect(Goals.short(Config, roster) == Goals.TEXT.follow)
	end)

	t.test("the short goal names the commonest untamed creature in an open zone", function()
		local roster = { c1 = { id = "puddle_newt", bond = 10, following = true } }
		t.expect(Goals.short(Config, roster) == "Next tame: Moss Hopper in Glimmer Pond")
		roster.c2 = { id = "moss_hopper", bond = 95 }
		roster.c1.bond = 10
		-- Ridge opens at 105 total bond: its Common comes first.
		t.expect(Goals.short(Config, roster) == "Next tame: Ember Fox in Ember Ridge")
		t.expect(Goals.long(Config, roster) == "Tame every creature: 2/5")
	end)

	t.test("with nothing left to tame, the next follower level-up is under 2 minutes", function()
		local roster = {}
		for i, creature in Config.collection.collectibles do
			roster[`c{i}`] = { id = creature.id, bond = 120, following = i <= 2 or nil }
		end
		roster.c2.bond = 140
		local goal = Goals.short(Config, roster)
		t.expect(goal == "Moss Hopper reaches Lv 4 in 10s", goal)
		-- No gap: every follower needs at most perLevel / perSecond seconds to level.
		t.expect(Config.bond.perLevel / Config.bond.perSecond <= 120)
		t.expect(Goals.long(Config, roster) == "Bond every creature to Lv 10: 0/5")
	end)

	t.test("every reachable roster shows both goals", function()
		for bond = 0, 600, 25 do
			local roster = { c1 = { id = "ember_fox", bond = bond, following = true } }
			t.expect(Goals.short(Config, roster) ~= "" and Goals.long(Config, roster) ~= "")
		end
	end)
end
