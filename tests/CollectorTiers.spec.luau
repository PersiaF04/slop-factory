-- Rebirth-gated characters (#295 part 9): Goofball Heist's richer goofballs ride the shared belt
-- for everyone, but only a player with enough rebirths can buy one, and the HUD names the next.
local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../games/goofball-heist/Config")
local Economy = require("../packages/framework/src/Economy")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/collector/src/shared/Rules")
local View = require("../templates/collector/src/shared/View")

local collection = Collectibles.new(Config.collection)

return function(t)
	t.test("the server refuses a gated character until the rebirths are in", function()
		local economy = Economy.new(Config.currencies)
		local inventory = Inventory.new({ collection = collection, capacity = 20, slots = 4 })
		local belt = { offers = {}, next = 0 }
		Rules.addOffer(Config, belt, "waffle_knight", 0)
		local data = Rules.defaults(Config)
		data.currencies.Cash, data.rebirths = 50000, 4
		local uid, reason = Rules.buy(Config, economy, inventory, "p", data, belt, "o1", 1)
		t.expect(uid == nil and reason == "needs more rebirths", tostring(reason))
		t.expect(data.currencies.Cash == 50000 and belt.offers.o1, "nothing spent, offer stays")
		data.rebirths = 5
		t.expect(Rules.buy(Config, economy, inventory, "p", data, belt, "o1", 1) == "i1")
		t.expect(data.currencies.Cash == 30000 and data.inventory.i1.id == "waffle_knight")
	end)

	t.test("goals skip gated characters and name the next one as the longer goal", function()
		local data = Rules.defaults(Config)
		data.rebirths = 6
		for i, id in { "moon_muffin", "moon_muffin", "moon_muffin", "moon_muffin" } do
			data.inventory[`i{i}`] = { id = id, equipped = true }
		end
		local goals = Rules.goals(Config, collection, data, 360, 4)
		t.expect(goals.next and goals.next.name == "Waffle Knight", "unlocked tier is next")
		t.expect(goals.unlock.name == "Gummy Golem" and goals.unlock.rebirths == 15)
		local _, long = View.goals(goals, "Cash")
		t.expect(string.find(long, "· Gummy Golem at rebirth 15", 1, true), long)
		data.rebirths = 30
		goals = Rules.goals(Config, collection, data, 360, 4)
		t.expect(goals.unlock == nil and goals.next.name == "Waffle Knight", "all open")
		t.expect(string.find(select(2, View.goals(goals, "Cash")), "Index 1/8", 1, true))
	end)

	t.test("the belt row shows the rebirths a gated character needs", function()
		local offers = { o1 = { id = "gummy_golem", expires = 9 } }
		local row = View.belt(collection, offers, 0, 10 ^ 6, 3)[1]
		t.expect(row.text == "Gummy Golem (Legendary)  Rebirth 15" and not row.canBuy, row.text)
		row = View.belt(collection, offers, 0, 10 ^ 6, 15)[1]
		t.expect(row.text == "Gummy Golem (Legendary)  $120000" and row.canBuy, row.text)
	end)
end
