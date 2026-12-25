local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/tycoon/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rebirth = require("../packages/framework/src/Rebirth")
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

	t.test("droppers pay on their interval, scaled and floored", function()
		local data = Rules.defaults(Config)
		t.expect(Rules.drops(Config, data, 1, 1) == 0, "nothing built")
		data.built = { dropper1 = true, dropper2 = true, conveyor = true }
		t.expect(Rules.drops(Config, data, 1, 1) == 1 and Rules.drops(Config, data, 2, 1) == 6)
		t.expect(Rules.drops(Config, data, 2, 2.5) == 15 and Rules.drops(Config, data, 3, 1.5) == 1)
	end)

	t.test("collecting moves pending cash into the balance once", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		t.expect(Rules.collect(Config, economy, "p", data) == 0, "empty collector")
		data.pending = 42
		t.expect(Rules.collect(Config, economy, "p", data) == 42 and data.currencies.Cash == 42)
		t.expect(Rules.collect(Config, economy, "p", data) == 0 and data.currencies.Cash == 42)
	end)

	t.test("idle income pays a capped share of the base's rate", function()
		local data = Rules.defaults(Config)
		data.built = { dropper1 = true, dropper2 = true }
		t.expect(Rules.perSecond(Config, data) == 3.5)
		t.expect(Rules.offline(Config, data, 1000, 1) == 0 and data.lastSeen == 1000, "first visit")
		t.expect(Rules.offline(Config, data, 1100, 2) == 350 and data.pending == 350)
		t.expect(Rules.offline(Config, data, 1e6, 1) == 12600, "capped at two hours")
		t.expect(
			Rules.offline(Config, data, 5, 1) == 0 and data.pending == 12950,
			"clock went back"
		)
	end)

	t.test("passes: cash bonus stacks with rebirths, auto collect flag", function()
		local none, all = function()
			return false
		end, function()
			return true
		end
		t.expect(
			select(1, Rules.perks(Config, none)) == 0 and not select(2, Rules.perks(Config, none))
		)
		local bonus, autoCollect = Rules.perks(Config, all)
		t.expect(bonus == 1 and autoCollect)
		local data = Rules.defaults(Config)
		t.expect(Rules.multiplier(Config, data, 0) == 1)
		data.rebirths = 2
		local stack =
			Multipliers.total({ rebirth = { Rebirth.bonus(Config.rebirth, 2) }, pass = { 1 } })
		t.expect(Rules.multiplier(Config, data, bonus) == 3 and stack == 3, "x1.5 rebirth, x2 pass")
	end)

	t.test("rebirth charges the formula and tears the base down", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.built, data.pending, data.currencies.Cash = { dropper1 = true }, 5, 9999
		t.expect(not Rebirth.perform(Config.rebirth, economy, "p", data), "too poor")
		data.currencies.Cash = 12000
		t.expect(Rebirth.perform(Config.rebirth, economy, "p", data) and data.currencies.Cash == 0)
		Rules.teardown(data)
		t.expect(data.rebirths == 1 and next(data.built) == nil and data.pending == 0)
		t.expect(Rebirth.cost(Config.rebirth, data.rebirths) == 20000)
	end)

	t.test("plots and button slots never overlap", function()
		local a, b = Rules.plotOrigin(1), Rules.plotOrigin(2)
		t.expect(a[1] == 0 and b[1] - a[1] > Rules.PLOT_SIZE, "a gap between plots")
		local half = Rules.PLOT_SIZE / 2
		for i = 1, #Config.buttons do
			local x, pad, build = Rules.slot(i)
			t.expect(math.abs(x) < half and math.abs(pad[3]) < half and pad[3] > build[3])
			t.expect(i == 1 or x > Rules.slot(i - 1), "one lane per button")
		end
	end)

	t.test("each second fills the collector; Auto Collect banks it", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.built = { dropper1 = true, dropper2 = true }
		Rules.tick(Config, economy, "p", data, 1, 1, false)
		Rules.tick(Config, economy, "p", data, 2, 2, false)
		t.expect(data.pending == 13 and data.currencies.Cash == 0, "1, then (1 + 5) x2")
		Rules.tick(Config, economy, "p", data, 3, 1, true)
		t.expect(data.pending == 0 and data.currencies.Cash == 14, "auto collected")
	end)

	t.test("HUD numbers abbreviate for small screens", function()
		t.expect(Rules.abbreviate(999) == "999" and Rules.abbreviate(1250) == "1.2K")
		t.expect(Rules.abbreviate(3_460_000) == "3.4M" and Rules.abbreviate(7.8e12) == "7.8T")
	end)
end
