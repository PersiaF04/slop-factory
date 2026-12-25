local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Config = require("../templates/defense/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local LiveEvents = require("../packages/framework/src/LiveEvents")
local Meta = require("../templates/defense/src/shared/Meta")
local Odds = require("../packages/framework/src/Odds")
local RandomPolicy = require("../packages/framework/src/RandomPolicy")
local RewardFx = require("../packages/framework/src/RewardFx")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local collection = Collectibles.new(Config.collection)

return function(t)
	t.test("defence sample config passes the framework validators", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh = SaveSchema.new({
			version = Config.saveVersion,
			defaults = Meta.defaults(Config),
			migrations = Meta.migrations,
		}):fresh()
		t.expect(fresh.units.pebble_flinger == 1 and fresh.loadout[1] == "pebble_flinger")
		t.expect(fresh.currencies.Gems == 0 and fresh.currencies.Coins == 0)
	end)

	t.test("summons are paid random items with published odds", function()
		local source = Meta.rollSources(Config)[1]
		t.expect(source.paid, "Gems come from the Summon Pack product")
		local rows = Odds.rows(Odds.weights(source.rarities, 1))
		t.expect(rows[1].text == "Common 70.00%" and rows[3].text == "Mythic 5.00%")
	end)

	t.test("a summon spends once and gives a unit; duplicates level it up to the max", function()
		local economy = Economy.new(Config.currencies)
		local data = Meta.defaults(Config)
		t.expect(
			not Meta.summon(Config, economy, "p", data, "frost_fern") and not data.units.frost_fern
		)
		data.currencies.Gems = 120
		t.expect(
			Meta.summon(Config, economy, "p", data, "frost_fern") and data.units.frost_fern == 1
		)
		t.expect(
			Meta.summon(Config, economy, "p", data, "frost_fern") and data.units.frost_fern == 2
		)
		t.expect(data.currencies.Gems == 20)
		data.units.frost_fern = 10
		Meta.give(Config, data, "frost_fern")
		t.expect(data.units.frost_fern == 10, "capped")
	end)

	t.test("restricted players buy a chosen unit at its average summon cost", function()
		local economy = Economy.new(Config.currencies)
		local data = Meta.defaults(Config)
		data.currencies.Gems = 2000
		local id, price = RandomPolicy.purchase(
			true,
			collection,
			Config.summon.cost,
			"spark_totem",
			function()
				error("restricted players never roll")
			end
		)
		t.expect(id == "spark_totem" and price == 1000, `price {price}`)
		t.expect(
			Meta.summon(Config, economy, "p", data, id :: string, price)
				and data.currencies.Gems == 1000
		)
	end)

	t.test("levels cost Coins, grow damage and stop at the max", function()
		local economy = Economy.new(Config.currencies)
		local data = Meta.defaults(Config)
		t.expect(Meta.levelCost(Config, 1) == 100 and Meta.levelCost(Config, 3) == 144)
		t.expect(not Meta.levelUp(Config, economy, "p", data, "pebble_flinger"), "no Coins")
		t.expect(not Meta.levelUp(Config, economy, "p", data, "spark_totem"), "not owned")
		data.currencies.Coins = 250
		t.expect(
			Meta.levelUp(Config, economy, "p", data, "pebble_flinger")
				and data.currencies.Coins == 150
		)
		t.expect(math.abs(Meta.damageBonus(Config, data, "pebble_flinger") - 0.1) < 1e-9)
		data.units.pebble_flinger = 10
		t.expect(
			not Meta.levelUp(Config, economy, "p", data, "pebble_flinger")
				and data.currencies.Coins == 150
		)
	end)

	t.test("loadouts hold different owned units, with an extra slot from the pass", function()
		local data = Meta.defaults(Config)
		data.units.frost_fern, data.units.spark_totem = 1, 1
		local slots = Meta.loadoutSlots(Config, function()
			return false
		end)
		t.expect(slots == 3 and Meta.loadoutSlots(Config, function(id)
			return id == 2
		end) == 4)
		t.expect(
			Meta.setLoadout(data, { "frost_fern", "spark_totem" }, slots)
				and data.loadout[2] == "spark_totem"
		)
		t.expect(
			not Meta.setLoadout(data, {}, slots)
				and not Meta.setLoadout(data, { "frost_fern", "frost_fern" }, slots)
		)
		t.expect(not Meta.setLoadout(data, { "ghost" }, slots), "not owned")
		t.expect(
			not Meta.setLoadout(data, { "pebble_flinger", "frost_fern", "spark_totem", "x" }, slots)
		)
		t.expect(Meta.matchSpeed(Config, function(id)
			return id == 3
		end) == 2)
	end)

	t.test("matches reward Coins per cleared wave and for winning", function()
		t.expect(Meta.reward(Config, { wave = 4, result = "lost" }) == 30)
		t.expect(Meta.reward(Config, { wave = 10, result = "won" }) == 200)
		t.expect(Meta.reward(Config, { wave = 0, result = "lost" }) == 0)
		local share = Config.rewards.killShare
		t.expect(
			Meta.reward(Config, { wave = 4, result = "lost", bounty = 100 }) == 30 + 100 * share
		)
	end)

	t.test("summon pity: a dry streak guarantees the pity rarity, and resets on one", function()
		local pools = { all = collection, pity = Collectibles.new(Meta.pitySpec(Config)) }
		t.expect(pools.pity.byId.spark_totem and not pools.pity.byId.frost_fern)
		local function common(pool)
			return if pool == pools.pity
				then pool.byId.spark_totem
				else collection.byId.pebble_flinger
		end
		local unit, dry = Meta.pityRoll(Config, pools, 0, common)
		t.expect(unit.id == "pebble_flinger" and dry == 1)
		unit, dry = Meta.pityRoll(Config, pools, 24, common)
		t.expect(unit.rarity == "Mythic" and dry == 0, "the 25th dry summon is a Mythic")
		unit, dry = Meta.pityRoll(Config, pools, 3, function()
			return collection.byId.spark_totem
		end)
		t.expect(dry == 0, "a lucky Mythic resets the meter")
		t.expect(Meta.pityText(Config, 3) == "Pity 3/25: Mythic or better by summon 25")
		local noPity = { summon = { currency = "Gems", cost = 50 }, collection = Config.collection }
		t.expect(Meta.pitySpec(noPity) == nil and Meta.pityText(noPity, 3) == nil)
		t.expect(select(2, Meta.pityRoll(noPity, pools, 99, common)) == 0)
	end)

	t.test("ascending a maxed unit resets it for a lasting Coins and damage bonus", function()
		local economy, data = Economy.new(Config.currencies), Meta.defaults(Config)
		data.currencies.Coins = 1000
		t.expect(not Meta.ascend(Config, economy, "p", data, "pebble_flinger"), "not maxed yet")
		data.units.pebble_flinger = Config.levels.max
		t.expect(Meta.ascend(Config, economy, "p", data, "pebble_flinger"))
		t.expect(data.units.pebble_flinger == 1 and data.ascended.pebble_flinger == 1)
		t.expect(data.currencies.Coins == 1000 - Meta.ascendCost(Config))
		t.expect(Meta.coinBonus(Config, data) == 1.25)
		t.expect(math.abs(Meta.damageBonus(Config, data, "pebble_flinger") - 0.25) < 1e-9)
		data.units.pebble_flinger, data.currencies.Coins = Config.levels.max, 0
		t.expect(not Meta.ascend(Config, economy, "p", data, "pebble_flinger"), "no Coins")
		t.expect(Meta.migrations[3]({}).ascended ~= nil)
	end)

	t.test("a Rare or Mythic summon is toasted to the server, a Common isn't", function()
		local fired = {}
		local remote = {
			FireAllClients = function(_, pull)
				table.insert(fired, pull)
			end,
		}
		local rarities = Config.collection.rarities
		t.expect(
			not RewardFx.toast(remote, rarities, { player = "A", item = "x", rarity = "Common" })
		)
		t.expect(RewardFx.toast(remote, rarities, { player = "A", item = "x", rarity = "Rare" }))
		t.expect(RewardFx.toast(remote, rarities, { player = "A", item = "x", rarity = "Mythic" }))
		t.expect(#fired == 2 and fired[2].rarity == "Mythic")
	end)

	t.test("a daily streak pays rising Coins once a day", function()
		local daily = Meta.daily(Config)
		t.expect(daily.currency == "Coins" and daily.rewards == Config.returns.daily)
		t.expect(Meta.daily({ rewards = Config.rewards }).rewards == Meta.DAILY)
		local economy, data = Economy.new(Config.currencies), Meta.defaults(Config)
		local day = 20000 * 86400
		t.expect(DailyStreak.claim(daily, economy, nil, data, day))
		t.expect(not DailyStreak.claim(daily, economy, nil, data, day + 60), "once a day")
		t.expect(
			DailyStreak.claim(daily, economy, nil, data, day + 86400) and data.daily.streak == 2
		)
		t.expect(economy:balance(data, "Coins") == 125)
	end)

	t.test("the weekend event boosts match Coins only on Saturday and Sunday UTC", function()
		local saturday = 2 * 86400 + 20000 * 7 * 86400 -- unix day 2 was a Saturday
		t.expect(Meta.eventBoost(Config, LiveEvents, saturday + 3600) == 1)
		t.expect(Meta.eventBoost(Config, LiveEvents, saturday + 86400 + 3600) == 1, "Sunday")
		t.expect(Meta.eventBoost(Config, LiveEvents, saturday + 2 * 86400 + 3600) == 0, "Monday")
		t.expect(Meta.eventBoost(Config, LiveEvents, saturday - 3600) == 0, "Friday")
		t.expect(Meta.eventBoost({ rewards = Config.rewards }, LiveEvents, saturday) == 0)
	end)

	t.test("the overnight cache pays Coins per hour away, capped, never for a new save", function()
		local seen = 1798200000
		t.expect(Meta.offline(Config, seen, seen + 2 * 3600) == 40)
		t.expect(Meta.offline(Config, seen, seen + 30 * 3600) == 240, "capped at 12 hours")
		t.expect(Meta.offline(Config, 0, seen) == 0 and Meta.offline(Config, seen, seen - 60) == 0)
		t.expect(Meta.offline({ rewards = Config.rewards }, seen, seen + 3600) == 0)
		t.expect(Meta.migrations[2]({ dry = 1 }).seenAt == 0)
	end)

	t.test("only a win pays summon currency, scaled by difficulty", function()
		local function gems(result, difficulty)
			return Meta.summonReward(
				Config,
				{ wave = 10, result = result, difficulty = difficulty }
			)
		end
		t.expect(
			gems("won", "normal") == 25 and gems("won", "hard") == 37 and gems("won", "easy") == 20
		)
		t.expect(gems("lost", "hard") == 0)
		-- Two Normal wins buy a summon: the collection never needs Robux.
		t.expect(2 * gems("won", "normal") >= Config.summon.cost)
		t.expect(Meta.summonReward({ rewards = {}, difficulties = Config.difficulties }, {
			result = "won",
			difficulty = "normal",
		}) == 0)
	end)

	t.test("loadout requests must be short lists of id strings", function()
		local check = Meta.idList(3)
		t.expect(check({}) and check({ "frost_fern", "spark_totem" }))
		t.expect(not check({ "a", "b", "c", "d" }) and not check("frost_fern") and not check({ 7 }))
		local mixed: { [any]: string } = { "a" }
		mixed.x = "b"
		t.expect(not check(mixed) and not check({ string.rep("x", 33) }))
	end)
end
