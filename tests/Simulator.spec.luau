local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/simulator/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rules = require("../templates/simulator/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

return function(t)
	t.test("sample config passes the framework validators", function()
		Collectibles.new(Config.collection)
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh =
			SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) })
				:fresh()
		t.expect(
			fresh.currencies.Breeze == 0 and fresh.currencies.Gems == 0 and fresh.rebirths == 0
		)
		t.expect(Config.zones[1].cost == 0, "first zone is free")
	end)

	t.test("training gain scales with zone and multipliers", function()
		t.expect(Rules.trainGain(Config, "meadow", 1) == 1)
		t.expect(Rules.trainGain(Config, "cliffs", 1) == 2)
		t.expect(Rules.trainGain(Config, "peak", 2.5) == 12)
		t.expect(Rules.trainGain(Config, "nowhere", 1) == 1, "unknown zone gives no bonus")
	end)

	t.test("zones unlock when bought", function()
		local data = Rules.defaults(Config)
		t.expect(
			Rules.isUnlocked(Config, data, "meadow")
				and not Rules.isUnlocked(Config, data, "cliffs")
		)
		data.zones.cliffs = true
		t.expect(
			Rules.isUnlocked(Config, data, "cliffs")
				and not Rules.isUnlocked(Config, data, "nowhere")
		)
	end)

	t.test("multiplier stack combines rebirths, pets and passes", function()
		local data = Rules.defaults(Config)
		t.expect(Multipliers.total(Rules.stack(Config, data, {}, 0)) == 1, "fresh player")
		data.rebirths = 2
		local total = Multipliers.total(Rules.stack(Config, data, { 0.5, 0.5 }, 1))
		t.expect(total == 2 * 2 * 2, `rebirth x2, pets x2, pass x2, got {total}`)
		t.expect(Rules.trainGain(Config, "cliffs", total) == 16)
	end)

	t.test("buying a zone spends its cost once", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Breeze = 6000
		t.expect(not Rules.unlockZone(Config, economy, "p", data, "peak"), "too expensive")
		t.expect(
			Rules.unlockZone(Config, economy, "p", data, "cliffs")
				and data.currencies.Breeze == 1000
		)
		t.expect(not Rules.unlockZone(Config, economy, "p", data, "cliffs"), "already owned")
		t.expect(not Rules.unlockZone(Config, economy, "p", data, "meadow"), "free zone")
		t.expect(Rules.isUnlocked(Config, data, "cliffs") and data.currencies.Breeze == 1000)
	end)
end
