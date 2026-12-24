local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/tycoon/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/tycoon/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

local function fresh()
	local data = Rules.defaults(Config)
	data.slot = 1
	return Economy.new(Config.currencies), data
end

return function(t)
	t.test("sample config passes the framework validators", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local save =
			SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) })
				:fresh()
		t.expect(save.currencies.Cash == 0 and save.slot == 0 and save.rebirths == 0)
		t.expect(table.find(Config.currencies, Config.currency) ~= nil, "currency is listed")
		t.expect(Config.buttons[1].cost == 0 and Config.buttons[2].cost == 0, "free start")
		t.expect(Config.buttons[1].kind == "dropper" and Config.buttons[2].kind == "collector")
	end)

	t.test("free buttons are bought in order", function()
		local economy, data = fresh()
		local ok = Rules.buy(Config, economy, "p", data, "bin")
		t.expect(not ok, "bin needs the drill first")
		t.expect(Rules.buy(Config, economy, "p", data, "drill"))
		t.expect(Rules.buy(Config, economy, "p", data, "bin"))
		t.expect(Rules.isBought(data, "drill") and Rules.isBought(data, "bin"))
	end)

	t.test("buy spends once and refuses when unaffordable or owned", function()
		local economy, data = fresh()
		Rules.buy(Config, economy, "p", data, "drill")
		Rules.buy(Config, economy, "p", data, "bin")
		local ok, reason = Rules.buy(Config, economy, "p", data, "belt")
		t.expect(not ok and reason ~= nil and not Rules.isBought(data, "belt"))
		data.currencies.Cash = 150
		t.expect(Rules.buy(Config, economy, "p", data, "belt"))
		t.expect(data.currencies.Cash == 50, "spent 100 once")
		local again = Rules.buy(Config, economy, "p", data, "belt")
		t.expect(not again and data.currencies.Cash == 50, "owned buttons are not rebought")
	end)

	t.test("buy needs a claimed plot and a known button", function()
		local economy, data = fresh()
		data.slot = 0
		local ok, reason = Rules.buy(Config, economy, "p", data, "drill")
		t.expect(not ok and reason == "no plot" and not Rules.isBought(data, "drill"))
		data.slot = 1
		t.expect(not Rules.buy(Config, economy, "p", data, "nope"))
		t.expect(Rules.button(Config, "nope") == nil and Rules.button(Config, "belt").cost == 100)
	end)
end
