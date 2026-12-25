local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/fighter/src/shared/Config")
local Raid = require("../templates/fighter/src/shared/Raid")
Raid.use(require("../packages/framework/src/Transform"))
local Rules = require("../templates/fighter/src/shared/Rules")

return function(t)
	t.test("the sample catalogue is valid and its only action is transform", function()
		local catalogue = Catalogue.new(Config.monetization, Config.currencies)
		for _, product in catalogue.products do
			t.expect(product.grant.action == nil or product.grant.action == "transform")
		end
	end)

	t.test("Instant Transform skips the total and the cooldown", function()
		local data = Rules.defaults(Config)
		t.expect(not Raid.transform(Config, data, 100), "untrained fighters cannot transform")
		t.expect(Raid.force(Config, data, 100) and Raid.multiplier(Config, data, 110) == 2)
		t.expect(Raid.force(Config, data, 140) and Raid.multiplier(Config, data, 165) == 2)
	end)

	t.test("Training Boost multiplies training only for owners", function()
		local owner, other = Rules.defaults(Config), Rules.defaults(Config)
		local boost = Rules.perks(Config, function(id)
			return id == 52
		end)
		Rules.train(Config, owner, "power", 1766619000, boost)
		Rules.train(
			Config,
			other,
			"power",
			1766619000,
			Rules.perks(Config, function()
				return false
			end)
		)
		t.expect(owner.stats.power == 2 and other.stats.power == 1)
	end)
end
