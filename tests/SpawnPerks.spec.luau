-- Spawn perks (#888): the spec's `spawn` block, the orb's cooldown and the potion's free first
-- pour then paid refills. Both grant timed boosts through Rules.addBoost.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/simulator/src/shared/Rules")
local Spec = require("../tools/factory/spec")

local function loadSpec(spawn: any?): (any, { string }?)
	local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
	spec.spawn = spawn
	return Spec.parse(serde.encode("yaml", spec), "simulator")
end

return function(t)
	t.test("kite-rush ships a 5-minute orb every 15 and a 5-Gem potion refill", function()
		local config =
			loadSpec(serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml")).spawn)
		local orb, potion = config.spawn.orb, config.spawn.potion
		t.expect(orb.boost == "breeze" and orb.seconds == 300 and orb.cooldown == 900, "the orb")
		t.expect(potion.boost == "luck" and potion.seconds == 300, "the potion")
		t.expect(potion.refill.currency == "Gems" and potion.refill.amount == 5, "a cheap refill")
	end)

	t.test("an empty block defaults; no block means no perks; a bad currency is flagged", function()
		local config = loadSpec({})
		t.expect(config.spawn.orb.cooldown == 900 and config.spawn.potion.refill.amount == 5)
		t.expect(loadSpec(nil).spawn == nil and Rules.spawnPerks(loadSpec(nil)) == nil)
		local _, errors = loadSpec({ potion = { refill = { currency = "Bananas", amount = 2 } } })
		t.expect(errors and table.concat(errors, ","):find("spawn.potion.refill", 1, true) ~= nil)
	end)

	t.test("a one-currency game refills in its only currency; default names translate", function()
		local spawn = Spec.spawnDefaults({}, { "Coins" })
		t.expect(spawn.potion.refill.currency == "Coins", "the only currency")
		local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))
		spec.spawn = {}
		spec.translations = { ["2x Luck Potion"] = { es = "Poción de suerte x2" } }
		local translated, errors = Spec.parse(serde.encode("yaml", spec), "simulator")
		t.expect(translated ~= nil, table.concat(errors or {}, "; "))
	end)

	t.test("the orb boosts once per cooldown", function()
		local config, data = loadSpec({}), {}
		t.expect(Rules.orbLeft(config, data, 1000) == 0, "ready on a new save")
		t.expect(Rules.takeOrb(config, data, 1000), "taken")
		t.expect(Rules.boostLeft(data, "breeze", 1000) == 300, "5 minutes of 2x Breeze")
		t.expect(Rules.orbLeft(config, data, 1100) == 800 and not Rules.takeOrb(config, data, 1100))
		t.expect(Rules.takeOrb(config, data, 1900), "ready again after 15 minutes")
		t.expect(not Rules.takeOrb(loadSpec(nil), {}, 0), "no spawn block, no orb")
	end)

	t.test("the first potion is free, then each refill costs Gems", function()
		local config = loadSpec({})
		local economy = Economy.new(config.currencies)
		local data = { currencies = { Breeze = 0, Gems = 6, Static = 0 } }
		t.expect(Rules.potionPrice(config, data) == 0, "free first")
		t.expect(Rules.drinkPotion(config, economy, nil, data, 10), "poured")
		t.expect(Rules.boostLeft(data, "luck", 10) == 300 and data.currencies.Gems == 6)
		t.expect(Rules.potionPrice(config, data) == 5, "then 5 Gems")
		t.expect(Rules.drinkPotion(config, economy, nil, data, 20), "a refill")
		t.expect(data.currencies.Gems == 1 and Rules.boostLeft(data, "luck", 20) == 590, "stacks")
		t.expect(not Rules.drinkPotion(config, economy, nil, data, 30), "can't afford another")
		t.expect(data.potions == 2, "a failed refill pours nothing")
	end)
end
