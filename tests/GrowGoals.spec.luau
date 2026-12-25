local Config = require("../templates/grow/src/shared/Config")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Economy = require("../packages/framework/src/Economy")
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
		t.expect(Goals.short(Config, view(data, 1), 0, 1) == "Glowbean ripe in 24s")
		t.expect(Goals.short(Config, view(data, 25), 0, 25) == "Harvest your Glowbean")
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
		t.expect(Goals.long(Config, view(data, 0), 120, 0) == "Save 120/250 to expand your plot")
		t.expect(Goals.long(Config, view(data, 0), 900, 0) == "Save 250/250 to expand your plot")
		data.extraSlots = Config.expansion.slots * Config.expansion.max
		for _, seed in Config.seeds do
			for _, variant in Rules.variants(Config, seed.id) do
				data.index[variant.key] = true
			end
		end
		local long = Goals.long(Config, view(data, 100), 120, 100)
		t.expect(long == "Save 120/500 for compost level 1 (+10% sell)", long)
		local function plain(now) -- a spec without compost ends on the weather
			local v = view(data, now)
			v.compostCost = nil
			return v
		end
		t.expect(Goals.long(Config, plain(100), 0, 100) == "Moonrain now: mutations x2 for 80s")
		t.expect(Goals.long(Config, plain(200), 0, 200) == "Starfall in 700s: mutations x5")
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
	t.test("the daily streak leads the goals and previews tomorrow once claimed", function()
		local daily = { currency = Config.coins, rewards = Config.daily.rewards, pause = true }
		local data, economy, day = Rules.defaults(Config), Economy.new(Config.currencies), 86400
		Rules.restock(Config, data, 0)
		local function hud(now)
			local v = view(data, now)
			v.daily = Rules.daily(Config, data, DailyStreak.next(daily, data, now))
			return v
		end
		t.expect(Goals.short(Config, hud(0), 0, 0) == "Claim day 1 reward (+20)")
		t.expect(DailyStreak.claim(daily, economy, "p", data, 0) and data.currencies.Coins == 20)
		local v = hud(10)
		t.expect(not v.daily.ready and v.daily.day == 2 and v.daily.reward == 40)
		t.expect(Goals.short(Config, v, 20, 10) == "Buy a Glowbean seed (10)")
		for k = 1, 6 do
			DailyStreak.claim(daily, economy, "p", data, k * day)
		end
		v = hud(7 * day)
		t.expect(v.daily.ready and v.daily.day == 8 and v.daily.reward == 20, "the list repeats")
		v = hud(30 * day)
		t.expect(v.daily.ready and v.daily.day == 8, "a missed week pauses the path")
	end)
	t.test("the crop index fills on harvest; a finished set sells for more", function()
		local data = Rules.defaults(Config)
		data.extraSlots = Config.expansion.slots * Config.expansion.max
		t.expect(
			Goals.long(Config, view(data, 0), 0, 0) == "Crop index 0/15: finish a set for +50% sell"
		)
		t.expect(Goals.index(Config, data.index)[1] == "Glowbean 0/3: ???, ???, ???")
		for _, roll in { 0.9, 0.02, 0.005 } do
			data.beds["1"] = { seed = "glowbean", plantedAt = 0, growSeconds = 60 }
			Rules.harvest(Config, data, 1, 60, function()
				return roll
			end)
		end
		t.expect(Rules.harvest(Config, data, 1, 60, math.random) == nil and #data.crops == 3)
		t.expect(Rules.setComplete(Config, data, "glowbean"))
		t.expect(not Rules.setComplete(Config, data, "dewmelon"))
		t.expect(
			Goals.index(Config, data.index)[1] == "Glowbean set +50%: Glowbean, Shimmering, Giant"
		)
		t.expect(
			Goals.long(Config, view(data, 0), 0, 0) == "Crop index 3/15: finish a set for +50% sell"
		)
		-- 15 plain + 45 Giant + 150 Shimmering, each with the 50% set bonus, floored.
		t.expect(Rules.sell(Config, Economy.new(Config.currencies), "p", data) == 314)
		t.expect(Rules.value(Config, { seed = "dewmelon" }, data) == 200, "no bonus off-set")
	end)

	t.test("the pity meter counts down to a sure mutation", function()
		local data = Rules.defaults(Config)
		t.expect(Goals.pity(Config, view(data, 0)) == "Sure mutation in 5 harvests")
		data.dry = Config.mutationPity - 1
		t.expect(Goals.pity(Config, view(data, 0)) == "Next harvest mutates!")
		local plain = table.clone(Config)
		plain.mutationPity = nil
		t.expect(Goals.pity(plain, view(data, 0)) == nil, "no meter without pity")
	end)
end
