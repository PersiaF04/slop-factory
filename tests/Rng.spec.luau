local Collectibles = require("../packages/framework/src/Collectibles")
local Odds = require("../packages/framework/src/Odds")
local Config = require("../templates/rng/src/shared/Config")
local Rules = require("../templates/rng/src/shared/Rules")

local POOLS = {
	all = Collectibles.new(Config.collection),
	pity = Collectibles.new(Rules.pitySpec(Config)),
}

local function rolls(data, luck: number, count: number): { [string]: number }
	local counts = {}
	for _ = 1, count do
		local item = Rules.roll(Config, POOLS, data, function(pool)
			return Odds.roll(pool, luck, math.random)
		end)
		counts[item.rarity] = (counts[item.rarity] or 0) + 1
	end
	return counts
end

return function(t)
	t.test("rolls follow the published odds", function()
		math.randomseed(7)
		local counts = rolls(Rules.defaults(), 1, 20000)
		t.expect(math.abs(counts.Common - 12000) < 400 and math.abs(counts.Rare - 1800) < 200)
		t.expect(math.abs(counts.Mythic - 100) < 45, `Mythic {counts.Mythic}`)
	end)

	t.test("pity guarantees the pity rarity on the after-th dry roll", function()
		local data = Rules.defaults()
		local commons = POOLS.all.byRarity.Common
		for _ = 1, Config.pity.after - 1 do
			Rules.roll(Config, POOLS, data, function(pool)
				t.expect(pool == POOLS.all, "early rolls use the full pool")
				return commons[1]
			end)
		end
		t.expect(data.dry == Config.pity.after - 1 and data.index.dust_mote == 59)
		local item = Rules.roll(Config, POOLS, data, function(pool)
			return Odds.roll(pool, 1, math.random)
		end)
		t.expect(Rules.rank(Config, item.rarity) >= 4 and data.dry == 0, item.rarity)
		local onlyRare = Collectibles.new(Rules.pitySpec(Config))
		t.expect(#onlyRare.rarities == 2 and onlyRare.byId.dust_mote == nil)
		local half = table.clone(Config)
		half.pity = { rarity = "Epic", after = 0.5 }
		t.expect(not pcall(Rules.pitySpec, half), "pity.after must be a whole number")
		math.randomseed(11)
		local long = Rules.defaults()
		rolls(long, 1, 5000)
		t.expect(long.dry < Config.pity.after, "the dry streak never reaches pity.after")
	end)
end
