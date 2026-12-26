-- Kite Rush's 2026-12-26 passes (Persia): the pure perk rules the server and client share.
local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")

-- A config whose pending passes got real ids, owning the named ones.
local function owning(...: string): (any, (number) -> boolean)
	local config, names = table.clone(Config), { ... }
	config.monetization = { products = {}, passes = {} }
	local owned = {}
	for index, entry in Config.monetization.passes do
		local copy = table.clone(entry)
		copy.id = if entry.id == 0 then index else entry.id
		table.insert(config.monetization.passes, copy)
		owned[copy.id] = table.find(names, entry.name) ~= nil
	end
	return config, function(id)
		return owned[id] == true
	end
end

return function(t)
	t.test("a pending pass (id 0) is never indexed nor looked up", function()
		-- Kite Rush's passes all have real ids now (#1034), so a synthetic pending entry
		-- keeps the id 0 guard covered.
		local config = table.clone(Config)
		config.monetization =
			{ passes = { { id = 0, name = "Later", perk = { slots = 3 } } }, products = {} }
		local catalogue = Catalogue.new(config.monetization, config.currencies)
		t.expect(catalogue.passes[0] == nil and catalogue.products[0] == nil)
		local asked = 0
		Rules.passPerk(config, function(id)
			asked += 1
			t.expect(id ~= 0, "looked up id 0")
			return true
		end, "slots")
		t.expect(asked == 0, "a pending pass is never looked up")
	end)

	t.test("+3 Pet Slots adds to the base and the rebirth perk slots", function()
		local config, owns = owning("+3 Pet Slots")
		local slots = Rules.passPerk(config, owns, "slots")
		t.expect(Rules.equipSlots(config, 2, slots) == Config.inventory.slots + 5)
		local _, none = owning()
		t.expect(Rules.equipSlots(config, 0, Rules.passPerk(config, none, "slots")) == 3)
	end)

	t.test("Auto Hatch and Zone Warp are owned flags", function()
		local config, owns = owning("Auto Hatch", "Zone Warp")
		t.expect(Rules.passPerk(config, owns, "autoHatch") == 1)
		t.expect(Rules.passPerk(config, owns, "warp") == 1)
		t.expect(Rules.passPerk(config, owns, "fastHatch") == 0)
	end)

	t.test("Auto Hatch: unlocked, affordable eggs every cooldown, anywhere", function()
		local data = Rules.defaults(Config)
		data.hatched = 1 -- past the first-hatch price (#888; tests/FirstHatch.spec.luau has it)
		local meadow, cliffs = Config.zones[1].id, Config.zones[2].id
		local cost = Rules.eggs(Config)[1].cost
		local cool = Rules.hatchCooldown(false)
		data.currencies[Config.egg.currency] = cost
		t.expect(Rules.autoHatch(Config, data, meadow, true, cool, false) == "hatch")
		t.expect(Rules.autoHatch(Config, data, meadow, true, cool / 2, false) == "wait")
		t.expect(Rules.autoHatch(Config, data, meadow, true, cool / 2, true) == "hatch", "fast")
		t.expect(Rules.autoHatch(Config, data, meadow, false, cool, false) == "stop", "no pass")
		t.expect(Rules.autoHatch(Config, data, cliffs, true, cool, false) == "stop", "locked zone")
		data.currencies[Config.egg.currency] = cost - 1
		t.expect(Rules.autoHatch(Config, data, meadow, true, cool, false) == "stop", "can't pay")
	end)

	t.test("Rebirth Rocket: 1.5 rebirths each, a whole count with the fraction carried", function()
		local config, owns = owning("Rebirth Rocket")
		local gain = Rules.passPerk(config, owns, "rebirthGain")
		t.expect(gain == 0.5)
		local data = { rebirths = 0 }
		for _ = 1, 4 do
			data.rebirths += 1 + Rules.rebirthExtra(data, gain) -- framework +1, then the extra
			t.expect(data.rebirths % 1 == 0, "the count stays whole")
		end
		t.expect(data.rebirths == 6 and data.rebirthCarry == nil, "4 rebirths count 6")
		local plain = { rebirths = 0 }
		plain.rebirths += 1 + Rules.rebirthExtra(plain, 0)
		t.expect(plain.rebirths == 1 and plain.rebirthCarry == nil, "no pass: 1 each")
		-- The rebirth multiplier reads the whole count, as Rules.stack always has.
		local stack = Rules.stack(Config, data, {}, 0)
		t.expect(stack.rebirth[1] == (1 + Config.rebirth.bonusPerRebirth) ^ 6 - 1, "6 compound")
	end)

	t.test("Fast Hatch halves cooldown and reveal and unlocks triple", function()
		local config, owns = owning("Fast Hatch")
		local fast = Rules.passPerk(config, owns, "fastHatch") > 0
		t.expect(fast and Rules.hatchCooldown(fast) == Rules.hatchCooldown(false) / 2)
		t.expect(Rules.hatchReveal(3, fast) == 1.5 and Rules.hatchReveal(3, false) == 3)
		t.expect(Rules.hatchCount(true, fast) == 3 and Rules.hatchCount(true, false) == 1)
		t.expect(Rules.hatchCount(nil, fast) == 1, "triple only when asked")
	end)

	t.test("Double Static doubles every event-currency earn", function()
		local config, owns = owning("Double Static")
		local perk = Rules.passPerk(config, owns, "eventCurrency")
		t.expect(Rules.eventEarn(25, perk) == 50 and Rules.eventEarn(25, 0) == 25)
	end)

	t.test("Rainbow Trail is a cosmetic matched by name", function()
		local config, owns = owning("Rainbow Trail")
		t.expect(Rules.passPerk(config, owns, "cosmetic", "rainbowTrail") == 1)
		t.expect(Rules.passPerk(config, owns, "cosmetic", "other") == 0)
		t.expect(Rules.passBonus(config, owns) == 0, "cosmetic only")
	end)
end
