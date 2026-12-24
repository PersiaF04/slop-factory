local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Rules = require("../templates/collector/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

return function(t)
	t.test("sample config passes the framework validators", function()
		local collection = Collectibles.new(Config.collection)
		Catalogue.new(Config.monetization, Config.currencies)
		local starter = Config.starter
		t.expect(collection.byId[starter.collectible] ~= nil, "starter character exists")
		t.expect(Config.inventory.slots <= Config.inventory.capacity)
	end)

	t.test("defaults are fresh and independent", function()
		local schema =
			SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) })
		local a, b = schema:fresh(), schema:fresh()
		t.expect(a.currencies.Coins == 0 and a.currencies.Gems == 0 and a.nextUid == 0)
		a.currencies.Coins = 5
		a.inventory.x = true
		t.expect(b.currencies.Coins == 0 and next(b.inventory) == nil, "no shared tables")
		t.expect(Rules.defaults(Config).currencies.Coins == 0)
	end)
end
