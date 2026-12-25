local Config = require("../templates/rng/src/shared/Config")
local Rules = require("../templates/rng/src/shared/Rules")

local function never()
	return false
end

return function(t)
	t.test("each rarity is a set with progress; finishing one adds permanent luck", function()
		local index = { dust_mote = 3 }
		local sets = Rules.sets(Config, index)
		t.expect(#sets == 5 and sets[1].rarity == "Common", "one set per rarity, in order")
		t.expect(sets[1].found == 1 and sets[1].total == 2, `{sets[1].found}/{sets[1].total}`)
		t.expect(Rules.setLuck(Config, index) == 0, "a half set pays nothing")
		index.dew_spark, index.void_halo = 1, 1
		t.expect(
			math.abs(Rules.setLuck(Config, index) - 2 * Rules.SET_LUCK) < 1e-9,
			"Common, Mythic"
		)
		local data = { index = index, potions = {} }
		t.expect(math.abs(Rules.luck(Config, data, 0, never) - 1.2) < 1e-9, "sets raise luck")
	end)

	t.test("set luck counts under the cap and passes still multiply it", function()
		local index = {}
		for _, item in Config.collection.collectibles do
			index[item.id] = 1
		end
		local data = { index = index, potions = { 100, 100, 100, 100, 100 } }
		t.expect(Rules.luck(Config, data, 0, never) == Config.luck.max, "capped")
		local charm = function(id)
			return id == 43
		end
		local plain = { index = index, potions = {} }
		t.expect(math.abs(Rules.luck(Config, plain, 0, charm) - 1.5 * 2) < 1e-9, "(1 + 5 sets) x 2")
	end)

	t.test("the HUD names the set expected soonest, then all sets done", function()
		t.expect(Rules.setLine(Config, {}) == "Set Common 0/2: +10% luck (now +0% luck)")
		local index = { dust_mote = 1, dew_spark = 1, moth_glow = 1 }
		t.expect(Rules.setLine(Config, index) == "Set Rare 0/1: +10% luck (now +20% luck)")
		for _, item in Config.collection.collectibles do
			index[item.id] = 1
		end
		t.expect(Rules.setLine(Config, index) == "All sets done: +50% luck")
	end)
end
