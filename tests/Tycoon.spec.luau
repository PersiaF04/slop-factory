local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/tycoon/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/tycoon/src/shared/Rules")
local SaveSchema = require("../packages/framework/src/SaveSchema")

return function(t)
	local economy = Economy.new(Config.currencies)
	local function claimed()
		local data = Rules.defaults(Config)
		data.slot = 1
		return data
	end

	t.test("sample config passes the framework validators", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local fresh =
			SaveSchema.new({ version = Config.saveVersion, defaults = Rules.defaults(Config) })
				:fresh()
		t.expect(fresh.currencies.Cash == 0 and fresh.buffer == 0 and fresh.rebirths == 0)
		local first, second = Config.buttons[1], Config.buttons[2]
		t.expect(first.cost == 0 and first.kind == "dropper", "free dropper first")
		t.expect(second.cost == 0 and second.kind == "collector", "free collector second")
		t.expect(Rules.button(Config, "nope") == nil)
	end)

	t.test("buying needs a claimed plot", function()
		local data = Rules.defaults(Config)
		local ok, reason = Rules.buy(Config, economy, "p", data, "dropper_1")
		t.expect(not ok and reason == "no plot claimed" and not Rules.isBought(data, "dropper_1"))
	end)

	t.test("buying follows requires and spends once", function()
		local data = claimed()
		t.expect(not Rules.buy(Config, economy, "p", data, "collector_1"), "requires dropper")
		t.expect(Rules.buy(Config, economy, "p", data, "dropper_1"))
		t.expect(not Rules.buy(Config, economy, "p", data, "dropper_1"), "already bought")
		t.expect(Rules.buy(Config, economy, "p", data, "collector_1"))
		t.expect(not Rules.buy(Config, economy, "p", data, "conveyor_1"), "cannot afford")
		t.expect(data.currencies.Cash == 0 and not Rules.isBought(data, "conveyor_1"))
		data.currencies.Cash = 30
		t.expect(Rules.buy(Config, economy, "p", data, "conveyor_1"))
		t.expect(data.currencies.Cash == 5 and Rules.isBought(data, "conveyor_1"))
		local ok, reason = Rules.buy(Config, economy, "p", data, "missing")
		t.expect(not ok and reason == "unknown button")
	end)
end
