local Config = require("../templates/grow/src/shared/Config")
local Goals = require("../templates/grow/src/shared/Goals")
local Rules = require("../templates/grow/src/shared/Rules")

local function view(data, now)
	return Rules.view(Config, data, 0, now)
end

return function(t)
	t.test("a new player buys, plants, harvests and sells, one step at a time", function()
		local data = Rules.defaults(Config)
		Rules.restock(Config, data, 0)
		t.expect(Goals.short(Config, view(data, 0), 10, 0) == "Buy a Glowbean seed (10)")
		data.seeds.glowbean = 1
		t.expect(Goals.short(Config, view(data, 0), 0, 0) == Goals.TEXT.plant:format("Glowbean"))
		Rules.plant(Config, data, 1, "glowbean", 0)
		t.expect(Goals.short(Config, view(data, 1), 0, 1) == "Glowbean ripe in 59s")
		t.expect(Goals.short(Config, view(data, 60), 0, 60) == "Harvest your Glowbean")
		table.insert(data.crops, { seed = "glowbean" })
		data.beds = {}
		t.expect(Goals.short(Config, view(data, 60), 0, 60) == "Sell 1 crops at the stand")
	end)

	t.test("the short goal picks the best affordable seed unless a bed is nearly ripe", function()
		local data = Rules.defaults(Config)
		Rules.restock(Config, data, 0)
		t.expect(Goals.short(Config, view(data, 0), 200, 0) == "Buy a Dewmelon seed (120)")
		data.beds["1"] = { seed = "glowbean", plantedAt = 0, growSeconds = 60 }
		t.expect(Goals.short(Config, view(data, 40), 200, 40) == "Glowbean ripe in 20s")
		data.shop.stock = {}
		t.expect(Goals.short(Config, view(data, 0), 200, 0) == "Glowbean ripe in 60s")
		data.beds = {}
		t.expect(Goals.short(Config, view(data, 100), 200, 100) == "Seed shop restocks in 200s")
	end)

	t.test("the long goal is the next expansion, then the next weather boost", function()
		local data = Rules.defaults(Config)
		t.expect(Goals.long(Config, view(data, 0), 120, 0) == "Save 120/500 to expand your plot")
		t.expect(Goals.long(Config, view(data, 0), 900, 0) == "Save 500/500 to expand your plot")
		data.extraSlots = Config.expansion.slots * Config.expansion.max
		t.expect(
			Goals.long(Config, view(data, 100), 0, 100) == "Moonrain now: mutations x2 for 80s"
		)
		t.expect(Goals.long(Config, view(data, 200), 0, 200) == "Starfall in 700s: mutations x5")
	end)

	t.test("every point of a day shows both goals", function()
		local data = Rules.defaults(Config)
		Rules.restock(Config, data, 0)
		data.extraSlots = Config.expansion.slots * Config.expansion.max
		for now = 0, 86400, 337 do
			local hud = Goals.hud(Config, view(data, now), now % 2000, now)
			t.expect(#hud:split("\n") == 2 and not hud:find("\n$"), hud)
		end
	end)
end
