local Collectibles = require("../packages/framework/src/Collectibles")
local Odds = require("../packages/framework/src/Odds")
local Config = require("../templates/rng/src/shared/Config")
local Rules = require("../templates/rng/src/shared/Rules")

local POOLS = {
	all = Collectibles.new(Config.collection),
	pity = Collectibles.new(Rules.pitySpec(Config)),
}
local function draw(pool)
	return Odds.roll(pool, 1, math.random)
end
local HOUR = 3600

return function(t)
	t.test("time away earns free rolls into the index, capped overnight", function()
		math.randomseed(3)
		local data = Rules.defaults()
		data.seenAt = 0
		local rolls, best = Rules.offline(Config, POOLS, data, 2 * HOUR + 59, draw)
		local total = 0
		for _, count in data.index do
			total += count
		end
		t.expect(rolls == 2 * Rules.OFFLINE.perHour and total == rolls, `{rolls} rolls, {total}`)
		t.expect(best ~= nil and data.seenAt == 2 * HOUR + 59, "the clock moves to now")
		local capped = Rules.offline(Config, POOLS, data, data.seenAt + 3 * 86400, draw)
		t.expect(capped == Rules.OFFLINE.maxHours * Rules.OFFLINE.perHour, `{capped}`)
	end)

	t.test(
		"the best overnight roll is the rarest, and offline rolls feed the pity meter",
		function()
			local data = Rules.defaults()
			data.seenAt, data.dry = 0, Config.pity.after - 2
			local seen = {}
			local _, best = Rules.offline(Config, POOLS, data, HOUR, function(pool)
				local item = pool.byRarity[pool.rarities[1].name][1] -- Common, or the pity tier
				table.insert(seen, item.rarity)
				return item
			end)
			t.expect(seen[1] == "Common" and seen[2] == Config.pity.rarity, table.concat(seen, ","))
			t.expect(
				best.rarity == Config.pity.rarity and data.dry == 2,
				`{best.rarity} {data.dry}`
			)
			t.expect(string.find(Rules.awayText(4, best), "rolled 4 times", 1, true) ~= nil)
		end
	)

	t.test("a first visit or a clock that went backwards earns nothing", function()
		local fresh = Rules.defaults()
		t.expect(Rules.offline(Config, POOLS, fresh, 10 * HOUR, draw) == 0)
		t.expect(fresh.seenAt == 10 * HOUR, "the first visit starts the clock")
		local skewed = Rules.defaults()
		skewed.seenAt = 10 * HOUR
		local rolls, best = Rules.offline(Config, POOLS, skewed, HOUR, draw)
		t.expect(rolls == 0 and best == nil and next(skewed.index) == nil)
	end)
end
