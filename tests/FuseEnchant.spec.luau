-- Fuse machine + Enchant altar (#888): the spec contract — validation, the dupe count a
-- fuse needs, the weighted form pick, shard costs and the save's item fields.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../games/kite-rush/Config")
local Economy = require("../packages/framework/src/Economy")
local Enchant = require("../templates/simulator/src/shared/Enchant")
local Fuse = require("../templates/simulator/src/shared/Fuse")
local Inventory = require("../packages/framework/src/Inventory")
local Rules = require("../templates/simulator/src/shared/Rules")

local spec = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))

local function rig(): (any, any, any)
	local economy = Economy.new(Config.currencies)
	local collection = Collectibles.new(Config.collection)
	local inventory = Inventory.new({
		collection = collection,
		capacity = Config.inventory.capacity,
		slots = Config.inventory.slots,
	})
	local data = Rules.defaults(Config)
	return economy, inventory, data
end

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
		t.expect(#Enchant.validate({
			currency = "Shards",
			enchants = { { id = "breeze", name = "Breeze", cost = 0.5 } },
		}, spec.currencies) > 0, "a fractional cost can never be charged")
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

	t.test("fuseCritter keeps one uid with a form and pays the shards", function()
		local economy, inventory, data = rig()
		data.inventory = {}
		for i = 1, 5 do
			data.inventory[`i{i}`] = { id = "gale_moth", equipped = false }
		end
		local ok, form = Rules.fuseCritter(
			Config,
			economy,
			inventory,
			"p",
			data,
			{ "i1", "i2", "i3", "i4", "i5" },
			function()
				return 0.5 -- lands golden
			end
		)
		t.expect(ok and form == "golden", "the fuse rolled a form")
		t.expect(data.inventory.i1.form == "golden", "the kept uid wears it")
		t.expect(
			data.inventory.i2 == nil and #Rules.petBonuses(Config, inventory, data) == 0,
			"the rest went"
		)
		t.expect(data.currencies.Shards == Config.fuse.shards, "the fuse paid its shards")
		local again, why = Rules.fuseCritter(
			Config,
			economy,
			inventory,
			"p",
			data,
			{ "i1", "i1", "i1", "i1", "i1" },
			math.random
		)
		t.expect(not again and why == "not owned", "one uid twice is not five dupes")
	end)

	t.test("fuseCritter wants one kind, all owned", function()
		local economy, inventory, data = rig()
		data.inventory = {
			i1 = { id = "gale_moth", equipped = false },
			i2 = { id = "gale_moth", equipped = false },
			i3 = { id = "gale_moth", equipped = false },
			i4 = { id = "gale_moth", equipped = false },
			i5 = { id = "puff_sprite", equipped = false },
		}
		local ok, why = Rules.fuseCritter(
			Config,
			economy,
			inventory,
			"p",
			data,
			{ "i1", "i2", "i3", "i4", "i5" },
			math.random
		)
		t.expect(not ok and why == "not all one critter", "a stranger breaks the fuse")
		t.expect(data.inventory.i1 and data.currencies.Shards == 0, "a refused fuse moves nothing")
	end)

	t.test("enchantCritter charges the shards and stamps one enchant", function()
		local economy, _, data = rig()
		data.currencies.Shards = 25
		data.inventory = { i1 = { id = "gale_moth", equipped = true } }
		t.expect(Rules.enchantCritter(Config, economy, "p", data, "i1", "breeze"), "breeze applies")
		t.expect(
			data.inventory.i1.enchant == "breeze" and data.currencies.Shards == 15,
			"it charged 10"
		)
		local broke = Rules.enchantCritter(Config, economy, "p", data, "i1", "giant")
		t.expect(not broke, "giant costs 20, 15 left")
		t.expect(
			data.inventory.i1.enchant == "breeze" and data.currencies.Shards == 15,
			"a failed charge keeps the enchant and the shards"
		)
		data.currencies.Shards = 30
		t.expect(
			Rules.enchantCritter(Config, economy, "p", data, "i1", "luck"),
			"a second enchant replaces"
		)
		t.expect(
			data.inventory.i1.enchant == "luck" and data.currencies.Shards == 15,
			"the replacement charged 15"
		)
		local _, why = Rules.enchantCritter(Config, economy, "p", data, "i9", "luck")
		t.expect(why == "not owned", "a missing uid")
		local escrowed = function(u)
			return u == "i1"
		end
		local held, why3 = Rules.enchantCritter(Config, economy, "p", data, "i1", "giant", escrowed)
		t.expect(not held and why3 == "in a trade", "an offered pet can't be stamped")
	end)

	t.test("fuseCritter refuses a uid held in a trade or a swap still applying", function()
		local economy, inventory, data = rig()
		data.inventory = {}
		for i = 1, 5 do
			data.inventory[`i{i}`] = { id = "gale_moth", equipped = false }
		end
		local uids = { "i1", "i2", "i3", "i4", "i5" }
		local held = function(uid)
			return uid == "i3"
		end
		local ok, why =
			Rules.fuseCritter(Config, economy, inventory, "p", data, uids, math.random, held)
		t.expect(not ok and why == "in a trade", "an offered pet can't be consumed")
		data.pendingTrades = { t1 = { give = {}, get = {} } }
		local again, why2 =
			Rules.fuseCritter(Config, economy, inventory, "p", data, uids, math.random)
		t.expect(not again and why2 == "trade in progress", "a journaled swap still applies")
	end)

	t.test("a full inventory's let-go never picks a finished critter", function()
		local _, _, data = rig()
		data.inventory = {
			i1 = { id = "gale_moth", equipped = false, form = "golden" },
			i2 = { id = "gale_moth", equipped = false },
			i3 = { id = "puff_sprite", equipped = false, enchant = "breeze" },
			i4 = { id = "puff_sprite", equipped = false },
		}
		local pick = Rules.spare(Config, data)
		t.expect(
			pick == "i2" or pick == "i4",
			`the let-go is a plain copy, never a finished one (got {pick})`
		)
	end)

	t.test("petBonuses folds a fused form and an enchant into equipped power", function()
		local _, inventory, data = rig()
		data.inventory = {
			i1 = { id = "gale_moth", equipped = true, form = "golden", enchant = "luck" },
			i2 = { id = "gale_moth", equipped = false },
		}
		local bonuses = Rules.petBonuses(Config, inventory, data)
		local base = inventory.collection.byId.gale_moth.bonus
		t.expect(
			#bonuses == 1 and bonuses[1] == base * 1.5 + 1,
			"golden x1.5 then luck +1, only equipped"
		)
	end)
end
