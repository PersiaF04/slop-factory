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
		t.expect(Rules.harvest(Config, data, 3, 59, always(0.9)) == nil, "not grown yet")
		t.expect(Rules.harvest(Config, data, 3, 60, always(0.9)).seed == "glowbean")
		t.expect(data.beds["3"] == nil and #data.crops == 1 and data.crops[1].mutation == nil)
		t.expect(Rules.harvest(Config, data, 3, 60, always(0.9)) == nil, "harvested once")
		t.expect(Rules.harvest(Config, data, 4, 60, always(0.9)) == nil, "empty bed")
	end)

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
		t.expect(Rules.value(Config, { seed = "retired" }) == 0, "seed left the spec")
	end)
end
