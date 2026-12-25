local Catalogue = require("../packages/framework/src/Catalogue")
local Config = require("../templates/grow/src/shared/Config")
local Rules = require("../templates/grow/src/shared/Rules")
local serde = require("@lune/serde")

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
end
