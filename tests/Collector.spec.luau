local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/collector/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local collection = Collectibles.new(Config.collection)
local function owns(ids: { number })
	return function(passId: number)
		return table.find(ids, passId) ~= nil
	end
end

return function(t)
	t.test("collector sample config passes the framework validators", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh =
			SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) })
				:fresh()
		t.expect(fresh.currencies.Cash == 0 and next(fresh.inventory) == nil)
		t.expect(table.find(Config.currencies, Config.cash), "cash is a currency")
	end)

	t.test("base slots grow with the Extra Slots pass", function()
		t.expect(Rules.slots(Config, owns({})) == 4)
		t.expect(Rules.slots(Config, owns({ 2 })) == 8)
		t.expect(Rules.slots(Config, owns({ 3 })) == 4, "Double Cash adds no slots")
		t.expect(Rules.passBonus(Config, owns({ 2 })) == 0)
		t.expect(Rules.passBonus(Config, owns({ 2, 3 })) == 1)
	end)

	t.test("only placed characters earn, and carried ones stop earning", function()
		local inventory = Inventory.new({ collection = collection, capacity = 20, slots = 2 })
		local data = Rules.defaults(Config)
		local a = inventory:add(data, "pickle_pharaoh") :: string
		local b = inventory:add(data, "wobblesock") :: string
		local c = inventory:add(data, "moon_muffin") :: string
		t.expect(Rules.income(collection, data, {}, 0) == 0, "nothing placed")
		t.expect(inventory:setEquipped(data, a, true) and inventory:setEquipped(data, b, true))
		t.expect(not inventory:setEquipped(data, c, true), "base slots are full")
		t.expect(Rules.income(collection, data, {}, 0) == 11)
		t.expect(Rules.income(collection, data, { [a] = true }, 0) == 2, "a is being stolen")
		t.expect(Rules.income(collection, data, {}, 1) == 22, "Double Cash")
		t.expect(Rules.income(collection, data, {}, 0.5) == 16, "income floors")
	end)
end
