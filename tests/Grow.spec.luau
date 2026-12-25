local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/grow/src/shared/Config")
local Economy = require("../packages/framework/src/Economy")
local Rules = require("../templates/grow/src/shared/Rules")
local serde = require("@lune/serde")

local function always(value)
	return function()
		return value
	end
end

return function(t)
	t.test("sample config passes the catalogue; a new save is empty", function()
		Catalogue.new(Config.monetization, Config.currencies)
		local data = Rules.defaults(Config)
		t.expect(data.currencies.Coins == 0 and #data.crops == 0)
		t.expect(Rules.slots(Config, data) == 6 and Rules.slots(Config, data, 6) == 12)
	end)

	t.test("planting uses one owned seed per empty bed", function()
		local data = Rules.defaults(Config)
		t.expect(not Rules.plant(Config, data, 1, "glowbean", 0), "no seed owned")
		data.seeds.glowbean = 1
		t.expect(not Rules.plant(Config, data, 7, "glowbean", 0), "beyond the plot")
		t.expect(not Rules.plant(Config, data, 1.5, "glowbean", 0), "not a bed")
		t.expect(not Rules.plant(Config, data, 1, "nothing", 0), "unknown seed")
		t.expect(Rules.plant(Config, data, 1, "glowbean", 0) and data.seeds.glowbean == 0)
		data.seeds.glowbean = 1
		t.expect(not Rules.plant(Config, data, 1, "glowbean", 0), "bed in use")
		t.expect(Rules.plant(Config, data, 7, "glowbean", 0, 1, 6), "pass bed")
	end)

	t.test("growth runs on real time, offline included, and the pass halves it", function()
		local data = Rules.defaults(Config)
		data.seeds.dewmelon = 2
		Rules.plant(Config, data, 1, "dewmelon", 1000)
		Rules.plant(Config, data, 2, "dewmelon", 1000, 0.5)
		t.expect(Rules.progress(data.beds["1"], 1300) == 0.5)
		t.expect(Rules.progress(data.beds["1"], 900) == 0, "clock went backwards")
		t.expect(Rules.progress(data.beds["1"], 1599) < 1, "not grown yet")
		-- Leave and rejoin: the save round-trips and the timer kept running.
		data = serde.decode("json", serde.encode("json", data))
		t.expect(Rules.progress(data.beds["2"], 1300) == 1)
		t.expect(Rules.progress(data.beds["1"], 1600) == 1 and data.beds["1"].seed == "dewmelon")
	end)

	t.test("a grown bed harvests once into the crop list", function()
		local data = Rules.defaults(Config)
		data.seeds.glowbean = 1
		Rules.plant(Config, data, 3, "glowbean", 0)
		t.expect(Rules.harvest(Config, data, 3, 24, always(0.9)) == nil, "not grown yet")
		t.expect(Rules.harvest(Config, data, 3, 25, always(0.9)).seed == "glowbean")
		t.expect(data.beds["3"] == nil and #data.crops == 1 and data.crops[1].mutation == nil)
		t.expect(Rules.harvest(Config, data, 3, 60, always(0.9)) == nil, "harvested once")
		t.expect(Rules.harvest(Config, data, 4, 60, always(0.9)) == nil, "empty bed")
	end)

	t.test(
		"pity: plain harvests in a row build to a sure mutation, which resets the meter",
		function()
			local data = Rules.defaults(Config)
			local found = {}
			for n = 1, Config.mutationPity + 1 do
				data.beds["1"] = { seed = "glowbean", plantedAt = 0, growSeconds = 1 }
				found[n] = Rules.harvest(Config, data, 1, 1, always(0.9)).mutation or "Plain"
			end
			t.expect(
				found[Config.mutationPity - 1] == "Plain" and found[Config.mutationPity] == "Giant"
			)
			t.expect(found[Config.mutationPity + 1] == "Plain" and data.dry == 1, "meter reset")
		end
	)

	t.test("mutation odds follow the config and weather boosts them", function()
		t.expect(Rules.mutation(Config, always(0.005)) == "Shimmering")
		t.expect(Rules.mutation(Config, always(0.03)) == "Giant")
		t.expect(Rules.mutation(Config, always(0.07)) == nil)
		t.expect(Rules.mutation(Config, always(0.07), 2) == "Giant", "boost doubles chances")
		local hits = 0
		math.randomseed(7)
		for _ = 1, 20000 do
			if Rules.mutation(Config, math.random) then
				hits += 1
			end
		end
		t.expect(hits > 20000 * 0.05 and hits < 20000 * 0.07, `6% expected, got {hits}`)
	end)

	t.test("selling pays mutation value once through the ledger", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.crops = { { seed = "glowbean" }, { seed = "glowbean", mutation = "Giant" } }
		t.expect(Rules.sell(Config, economy, "p", data) == 60 and data.currencies.Coins == 60)
		t.expect(Rules.sell(Config, economy, "p", data) == 0 and data.currencies.Coins == 60)
		-- A live-config event boost (+1 = double) scales the sale, floored.
		data.crops = { { seed = "glowbean" } }
		t.expect(Rules.sell(Config, economy, "p", data, 1) == 30 and data.currencies.Coins == 90)
		-- LiveOps pays the spec's streak, and a missed day pauses it (#335).
		t.expect(Config.liveops.streak.pause and Config.liveops.streak.currency == Config.coins)
		t.expect(Rules.value(Config, { seed = "retired" }) == 0, "seed left the spec")
	end)

	t.test("the shop sells its stock, then restocks on its timer or on demand", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Coins = 1600
		t.expect(Rules.buySeed(Config, economy, "p", data, "starroot", 100), "first visit stocks")
		t.expect(data.seeds.starroot == 1 and data.currencies.Coins == 100)
		t.expect(not Rules.buySeed(Config, economy, "p", data, "starroot", 399), "sold out")
		t.expect(Rules.buySeed(Config, economy, "p", data, "glowbean", 399))
		t.expect(data.shop.stock.glowbean == 23 and data.currencies.Coins == 90)
		data.currencies.Coins = 1500
		t.expect(Rules.buySeed(Config, economy, "p", data, "starroot", 400), "restocked at 400")
		t.expect(not Rules.restock(Config, data, 401) and data.shop.stock.starroot == 0)
		t.expect(Rules.restock(Config, data, 401, true) and data.shop.stock.starroot == 1)
		t.expect(data.shop.restockAt == 701, "Restock Now restarts the timer")
		t.expect(not Rules.buySeed(Config, economy, "p", data, "starroot", 402), "can't afford")
		t.expect(data.shop.stock.starroot == 1 and data.seeds.starroot == 2)
		t.expect(not Rules.buySeed(Config, economy, "p", data, "nothing", 402), "unknown seed")
	end)

	t.test("expansions add beds at rising prices up to the cap", function()
		local economy = Economy.new(Config.currencies)
		local data = Rules.defaults(Config)
		data.currencies.Coins = 2500
		for n = 1, 4 do
			t.expect(Rules.expansionCost(Config, data) == 250 * n)
			t.expect(Rules.expand(Config, economy, "p", data))
		end
		t.expect(Rules.slots(Config, data) == 18 and data.currencies.Coins == 0)
		t.expect(
			Rules.expansionCost(Config, data) == nil
				and not Rules.expand(Config, economy, "p", data)
		)
	end)

	t.test("weather follows the clock and cycles its events", function()
		t.expect(
			Rules.weather(Config, 0).id == "Moonrain" and Rules.weather(Config, 179).boost == 2
		)
		t.expect(Rules.weather(Config, 180) == nil and Rules.weather(Config, 899) == nil)
		t.expect(
			Rules.weather(Config, 900).id == "Starfall"
				and Rules.weather(Config, 1800).id == "Moonrain"
		)
	end)

	t.test("pass perks stack, and the view is the owner's own garden", function()
		local owned = { [32] = true, [33] = true }
		local slots, growth = Rules.perks(Config, function(id)
			return owned[id] == true
		end)
		t.expect(slots == 6 and growth == 0.5)
		t.expect(select(
			2,
			Rules.perks(Config, function()
				return false
			end)
		) == 1)
		local data = Rules.defaults(Config)
		data.crops = { { seed = "glowbean" } }
		local view = Rules.view(Config, data, slots, 0)
		t.expect(view.slots == 12 and view.crops == 1 and view.weather == "Moonrain")
		local keys = {}
		for key in view do
			table.insert(keys, key)
		end
		table.sort(keys)
		t.expect(
			table.concat(keys, ",")
				== "beds,compost,cropKeys,crops,dry,expansionCost,index,seeds,shop,slots,weather",
			"only the owner's garden; balances go via leaderstats"
		)
		t.expect(view.expansionCost == 250)
		t.expect(Rules.view(Config, data, 0, 200).weather == nil)
	end)

	t.test("one plot per player, freed on leave", function()
		local plots = { false, false }
		t.expect(Rules.claim(plots, "a") == 1 and Rules.claim(plots, "b") == 2)
		t.expect(Rules.claim(plots, "a") == nil, "already has a plot")
		t.expect(Rules.claim(plots, "c") == nil, "server full")
		t.expect(Rules.release(plots, "a") == 1 and Rules.claim(plots, "c") == 1)
		t.expect(Rules.release(plots, "nobody") == nil)
	end)

	t.test("bed labels show empty, growing and ready", function()
		local planting = { seed = "dewmelon", plantedAt = 0, growSeconds = 600 }
		t.expect(Rules.label(Config, nil, 0) == "Empty")
		t.expect(Rules.label(Config, planting, 150) == "Dewmelon 25%")
		local text, ready = Rules.label(Config, planting, 600)
		t.expect(text == "Harvest Dewmelon" and ready)
		t.expect(
			Rules.label(Config, { seed = "gone", plantedAt = 0, growSeconds = 1 }, 0) == "gone 0%"
		)
	end)
	t.test("every bed fits on its plot, clear of the stand and its neighbours", function()
		local maxBeds = Config.slots + Config.expansion.slots * Config.expansion.max + 6
		local seen = {}
		for bed = 1, maxBeds do
			local x, z = Rules.bedOffset(bed)
			t.expect(
				math.abs(x) + 4 <= 40 and z + 4 <= 40 and z - 4 > -32,
				`bed {bed} off the plot`
			)
			for other, at in seen do
				local apart = math.max(math.abs(at[1] - x), math.abs(at[2] - z))
				t.expect(apart >= 9, `beds {other} and {bed} overlap`)
			end
			seen[bed] = { x, z }
		end
		t.expect(Rules.plantHeight(0) == 0.5 and Rules.plantHeight(1) == 4)
		t.expect(Rules.plantHeight(0.5) > Rules.plantHeight(0.4) and Rules.plantHeight(2) == 4)
	end)
	t.test("visits cycle through the other gardens in the server and wrap", function()
		t.expect(Rules.nextHost({ 7 }, 7) == nil, "alone")
		local hosts = { 30, 7, 12 }
		t.expect(Rules.nextHost(hosts, 7) == 12)
		t.expect(Rules.nextHost(hosts, 7, 12) == 30)
		t.expect(Rules.nextHost(hosts, 7, 30) == 12, "wraps, never home")
		t.expect(Rules.nextHost(hosts, 12, 7) == 30 and Rules.nextHost({ 7, 12 }, 7, 99) == 12)
	end)
	t.test("only a 1%-or-rarer mutation is announced to the server", function()
		t.expect(Rules.announces(Config, "Shimmering") and not Rules.announces(Config, "Giant"))
		t.expect(not Rules.announces(Config, nil) and not Rules.announces(Config, "Gone"))
	end)
end
