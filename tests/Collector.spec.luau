local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Rules = require("../templates/collector/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

return function(t)
	t.test("sample config passes the framework validators", function()
		local collection = Collectibles.new(Config.collection)
		Catalogue.new(Config.monetization, Config.currencies)
		for rarity in Config.steal.chance do
			local known = false
			for _, r in Config.collection.rarities do
				known = known or r.name == rarity
			end
			t.expect(known, "steal chance for unknown rarity " .. rarity)
		end
		t.expect(collection ~= nil)
		t.expect(Config.inventory.slots <= Config.inventory.capacity)
	end)

	t.test("defaults build a fresh save and are not shared", function()
		local fresh =
			SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) })
				:fresh()
		t.expect(fresh.currencies.Coins == 0 and fresh.currencies.Gems == 0)
		t.expect(fresh.defence == 0 and fresh.lockedUntil == 0 and #fresh.thefts == 0)
		local a, b = Rules.defaults(Config), Rules.defaults(Config)
		a.inventory.x = true
		a.thefts[1] = {}
		t.expect(next(b.inventory) == nil and #b.thefts == 0, "defaults must return fresh tables")
	end)
end
