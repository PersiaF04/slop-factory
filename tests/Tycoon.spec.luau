local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/tycoon/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/tycoon/src/shared/Rules")

return function(t)
	t.test("sample config passes the catalogue and starts with a free dropper", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local data = Rules.defaults(Config)
		t.expect(data.currencies.Cash == 0 and data.pending == 0 and data.rebirths == 0)
		t.expect(Rules.available(Config, data, "dropper1") and Config.buttons[1].cost == 0)
	end)

	t.test("one plot per player, freed on leave", function()
		local plots = { false, false }
		t.expect(Rules.claim(plots, "a") == 1 and Rules.claim(plots, "b") == 2)
		t.expect(Rules.claim(plots, "a") == nil, "already has a plot")
		t.expect(Rules.claim(plots, "c") == nil, "server full")
		t.expect(Rules.release(plots, "a") == 1 and Rules.claim(plots, "c") == 1)
		t.expect(Rules.release(plots, "nobody") == nil)
	end)

	t.test("buttons build in order and charge once", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Cash = 300
		t.expect(not Rules.buy(Config, economy, "p", data, "conveyor"), "needs dropper1 first")
		t.expect(Rules.buy(Config, economy, "p", data, "dropper1") and data.currencies.Cash == 300)
		t.expect(Rules.buy(Config, economy, "p", data, "conveyor") and data.currencies.Cash == 250)
		t.expect(not Rules.buy(Config, economy, "p", data, "conveyor"), "already built")
		t.expect(not Rules.buy(Config, economy, "p", data, "walls"), "needs dropper2")
		t.expect(Rules.buy(Config, economy, "p", data, "dropper2") and data.currencies.Cash == 50)
		data.built.dropper2 = nil
		data.currencies.Cash = 10
		t.expect(not Rules.buy(Config, economy, "p", data, "dropper2"), "can't afford")
		t.expect(data.currencies.Cash == 10 and not data.built.dropper2)
		t.expect(not Rules.buy(Config, economy, "p", data, "nothing"), "unknown button")
	end)
end
