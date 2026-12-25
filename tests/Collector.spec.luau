local Catalogue = require("../packages/framework/src/Catalogue")
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/collector/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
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
	t.test("the belt keeps at most `size` live offers and drops expired ones", function()
		local belt = { offers = {}, next = 0 }
		for _ = 1, 7 do
			Rules.addOffer(Config, belt, "bagelphant", 0)
		end
		t.expect(belt.offers.o5 and not belt.offers.o6, "full at 5")
		Rules.addOffer(Config, belt, "toastronaut", 20)
		t.expect(belt.offers.o6 and not belt.offers.o1, "old offers expired at their lifetime")
		t.expect(belt.offers.o6.id == "toastronaut" and belt.offers.o6.expires == 40)
	end)

	t.test("a belt offer is sold exactly once, to a buyer who can pay and has room", function()
		local economy = Economy.new(Config.currencies)
		local inventory = Inventory.new({ collection = collection, capacity = 1, slots = 1 })
		local belt = { offers = {}, next = 0 }
		Rules.addOffer(Config, belt, "pickle_pharaoh", 0)
		Rules.addOffer(Config, belt, "wobblesock", 0)
		local rich, poor = Rules.defaults(Config), Rules.defaults(Config)
		rich.currencies.Cash, poor.currencies.Cash = 1000, 10
		local function buy(data, uid, now)
			return Rules.buy(Config, economy, inventory, "p", data, belt, uid, now)
		end
		t.expect(buy(poor, "o1", 1) == nil and belt.offers.o1, "can't afford: offer stays")
		t.expect(buy(rich, "o1", 20) == nil and rich.currencies.Cash == 1000, "expired")
		t.expect(buy(rich, "o1", 1) == "i1" and rich.currencies.Cash == 600)
		t.expect(rich.inventory.i1.id == "pickle_pharaoh" and belt.offers.o1 == nil)
		t.expect(buy(poor, "o1", 1) == nil, "already sold")
		local _, reason = buy(rich, "o2", 1)
		t.expect(reason == "storage full" and rich.currencies.Cash == 600 and belt.offers.o2)
		t.expect(buy(rich, "o9", 1) == nil, "unknown offer")
	end)

	t.test("bases take the lowest free plot", function()
		t.expect(Rules.freePlot({}) == 1 and Rules.freePlot({ a = 1, b = 3 }) == 2)
		t.expect(Rules.freePlot({ a = 2, b = 1 }) == 3)
	end)

	t.test("a base shows its placed characters, carried uids and lock to everyone", function()
		local data = Rules.defaults(Config)
		data.inventory = {
			i1 = { id = "bagelphant", equipped = true },
			i2 = { id = "toastronaut", equipped = false },
		}
		local view = Rules.baseView(data, 2, { i1 = true }, true)
		t.expect(view.plot == 2 and view.placed.i1 == "bagelphant" and view.placed.i2 == nil)
		t.expect(view.carried.i1 and view.locked)
	end)

	t.test("a trade opens only once both players have asked each other", function()
		local asked = {}
		t.expect(not Rules.ask(asked, "a", "a"), "not with yourself")
		t.expect(not Rules.ask(asked, "a", "b") and asked.a == "b")
		t.expect(not Rules.ask(asked, "a", "b"), "asking twice is not consent")
		t.expect(not Rules.ask(asked, "c", "a") and asked.c == "a")
		t.expect(Rules.ask(asked, "b", "a") and asked.a == nil and asked.b == nil)
	end)

	t.test("trade offers must be short lists of uid strings", function()
		local check = Rules.uidList(3)
		t.expect(check({}) and check({ "i1", "i2", "i3" }))
		t.expect(not check({ "i1", "i2", "i3", "i4" }) and not check("i1") and not check({ 1 }))
		local mixed: { [any]: string } = { "i1" }
		mixed.x = "i2"
		t.expect(not check(mixed) and not check({ string.rep("i", 17) }))
	end)
end
