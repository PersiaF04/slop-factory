local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/defense/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Meta = require("../templates/defense/src/shared/Meta")
local Odds = require("../packages/framework/src/Odds")
local RandomPolicy = require("../packages/framework/src/RandomPolicy")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local collection = Collectibles.new(Config.collection)

return function(t)
	t.test("defence sample config passes the framework validators", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh =
			SaveSchema.new({ version = Config.saveVersion, defaults = Meta.defaults(Config) })
				:fresh()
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
end
