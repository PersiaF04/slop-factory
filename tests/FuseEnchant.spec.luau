-- Fuse machine + Enchant altar (#888): the spec contract — validation, the dupe count a
-- fuse needs, the weighted form pick, shard costs and the save's item fields.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Enchant = require("../templates/simulator/src/shared/Enchant")
local Fuse = require("../templates/simulator/src/shared/Fuse")

local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))

return function(t)
	t.test("the kite-rush block validates clean", function()
		t.expect(#Fuse.validate(spec.fuse, spec) == 0, "fuse")
		t.expect(#Enchant.validate(spec.enchant, spec.currencies) == 0, "enchant")
		t.expect(table.find(spec.currencies, "Shards") ~= nil, "Shards is a currency")
	end)

	t.test("validate rejects the shape breaks", function()
		t.expect(
			#Fuse.validate({ count = 1, shards = 0, forms = spec.fuse.forms }, spec) > 0,
			"one in"
		)
		t.expect(#Fuse.validate({
			count = 5,
			shards = 5,
			forms = { spec.fuse.forms[1], spec.fuse.forms[1] },
		}, spec) > 0, "duplicate form")
		t.expect(
			#Enchant.validate(
					{ currency = "Nope", enchants = spec.enchant.enchants },
					spec.currencies
				) > 0,
			"unknown currency"
		)
		t.expect(#Enchant.validate(spec.enchant, { "Breeze" }) > 0, "Shards missing")
	end)

	t.test("validate rejects the contract breaks", function()
		local shortfall = {
			count = 5,
			shards = 0,
			forms = {
				{ id = "golden", name = "Golden", chance = 0.5, power = 1.5 },
				{ id = "storm_charged", name = "Storm", chance = 0.2, power = 2.5 },
			},
		}
		t.expect(#Fuse.validate(shortfall, spec) > 0, "chances must total 1")
		t.expect(
			#Fuse.validate(spec.fuse, { currencies = { "Breeze" }, inventory = spec.inventory }) > 0,
			"a shard payout without the Shards currency"
		)
		t.expect(
			#Fuse.validate(
					spec.fuse,
					{ currencies = spec.currencies, inventory = { capacity = 3, slots = 3 } }
				) > 0,
			"a recipe bigger than the inventory"
		)
		local unreachable = {
			count = 5,
			shards = 0,
			forms = {
				{ id = "golden", name = "Golden", chance = 1, power = 1.5 },
				{ id = "storm_charged", name = "Storm", chance = 1e-7, power = 2.5 },
			},
		}
		t.expect(#Fuse.validate(unreachable, spec) > 0, "a form after a 100% roll can't happen")
		local poweredGiant = {
			currency = "Shards",
			enchants = { { id = "giant", name = "Giant", cost = 20, bonus = 1 } },
		}
		t.expect(
			#Enchant.validate(poweredGiant, spec.currencies) > 0,
			"giant is a finish — a bonus is a lie"
		)
	end)

	t.test("fuseable counts full duplicate sets over the save's inventory", function()
		local data = { inventory = {} }
		for i = 1, 5 do
			data.inventory[`i{i}`] = { id = "storm_frog", equipped = false }
		end
		data.inventory.i6 = { id = "gale_moth", equipped = false }
		local sets = Fuse.fuseable(spec.fuse, data)
		t.expect(sets.storm_frog == 1, "five of a kind fuses once")
		t.expect(sets.gale_moth == nil, "a single doesn't")
		data.inventory.i7 = { id = "storm_frog", equipped = false }
		t.expect(Fuse.fuseable(spec.fuse, data).storm_frog == 1, "six is still one set")
	end)

	t.test("the form pick rides the injected die", function()
		t.expect(Fuse.form(spec.fuse, function()
			return 0.5
		end) == "golden", "common roll")
		t.expect(Fuse.form(spec.fuse, function()
			return 0.95
		end) == "storm_charged", "rare roll")
		t.expect(Fuse.power(spec.fuse, "storm_charged", 10) == 25, "the form's power applies")
	end)

	t.test("enchants price and bonus by id", function()
		t.expect(Enchant.cost(spec.enchant, "breeze") == 10, "breeze costs its shards")
		t.expect(Enchant.cost(spec.enchant, "giant") == 20, "giant costs its shards")
		t.expect(Enchant.cost(spec.enchant, "nope") == nil, "unknown enchant")
		t.expect(Enchant.bonus(spec.enchant, "luck") == 1, "luck adds its bonus")
		t.expect(Enchant.bonus(spec.enchant, "giant") == 0, "giant is a finish, no power")
	end)
end
