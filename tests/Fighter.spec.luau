local Config = require("../templates/fighter/src/shared/Config")
local Rules = require("../templates/fighter/src/shared/Rules")

return function(t)
	t.test("training adds gain times the server multiplier, paced by the cooldown", function()
		local data = {}
		t.expect(Rules.train(Config, data, "power", 100, 1))
		local ok, reason = Rules.train(Config, data, "power", 100.1, 1)
		t.expect(not ok and reason == "too fast" and data.stats.power == 1)
		t.expect(Rules.train(Config, data, "power", 100.5, 2) and data.stats.power == 3)
		t.expect(
			Rules.train(Config, data, "speed", 101, 0.5) and data.stats.speed == 1,
			"never below x1"
		)
	end)

	t.test("unknown stats are refused and a backwards clock does not lock training", function()
		local data = {}
		t.expect(not Rules.train(Config, data, "luck", 0, 1) and data.stats == nil)
		Rules.train(Config, data, "spirit", 500, 1)
		t.expect(Rules.train(Config, data, "spirit", 10, 1) and data.stats.spirit == 2)
	end)

	t.test("property: a burst of intents trains at most once per cooldown", function()
		local data = {}
		for i = 0, 999 do
			Rules.train(Config, data, "power", i * 0.01, 1) -- 10 seconds of spam
		end
		t.expect(data.stats.power <= 10 / Config.train.cooldown + 1, tostring(data.stats.power))
	end)

	t.test("ranks run E to S by total stats", function()
		t.expect(Rules.rank(Config, 0).id == "E" and Rules.rank(Config, 99).id == "E")
		t.expect(Rules.rank(Config, 100).id == "D" and Rules.rank(Config, 29999).id == "A")
		t.expect(
			Rules.rank(Config, 10 ^ 9).id == "S" and Rules.rank(Config, 10 ^ 9).name == "Sunburst"
		)
		t.expect(Rules.total(Config, { stats = { power = 60, speed = 30, spirit = 10 } }) == 100)
	end)

	t.test("techniques unlock by their own stat", function()
		local data = { stats = { power = 30, speed = 10, spirit = 60 } }
		local ids = {}
		for _, technique in Rules.techniques(Config, data) do
			table.insert(ids, technique.id)
		end
		t.expect(table.concat(ids, ",") == "crash_spoon,lantern_heart", table.concat(ids, ","))
		t.expect(#Rules.techniques(Config, {}) == 0)
	end)

	t.test("a fresh save trains from zero and the view shows rank and techniques", function()
		local data = Rules.defaults(Config)
		t.expect(data.currencies.Coins == 0 and data.stats.power == 0)
		t.expect(Rules.train(Config, data, "power", 1766619000, 1), "a zero timer never blocks")
		data.stats.power, data.stats.spirit = 30, 70
		local view = Rules.view(Config, data)
		t.expect(view.total == 100 and view.rank == "D" and view.rankName == "Puddle")
		t.expect(
			table.concat(view.techniques, ",") == "crash_spoon,lantern_heart"
				and view.transformedAt == 0
		)
	end)
end
