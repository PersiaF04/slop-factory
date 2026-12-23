local Economy = require("../packages/framework/src/Economy")
local Multipliers = require("../packages/framework/src/Multipliers")
local Rebirth = require("../packages/framework/src/Rebirth")

local config = {
	currency = "Coins",
	baseCost = 1000,
	growth = 1.5,
	bonusPerRebirth = 0.5,
	reset = { "Coins" },
}

return function(t)
	t.test("property: rebirth cost grows with every rebirth", function()
		math.randomseed(7)
		for _ = 1, 200 do
			local c = { baseCost = math.random(1, 10 ^ 6), growth = 1 + math.random() * 2 }
			local previous = 0
			for n = 0, 20 do
				local cost = Rebirth.cost(c :: any, n)
				t.expect(cost >= c.baseCost and cost >= previous, `cost fell at rebirth {n}`)
				previous = cost
			end
		end
	end)

	t.test("property: multiplier stack is order-free, at least 1 and monotone", function()
		math.randomseed(99)
		for _ = 1, 500 do
			local stack, reversed = {}, {}
			for _, source in Multipliers.SOURCES do
				local bonuses = { math.random() * 3, math.random() }
				stack[source] = bonuses
				reversed[source] = { bonuses[2], bonuses[1] }
			end
			local total = Multipliers.total(stack)
			t.expect(total >= 1 and math.abs(total - Multipliers.total(reversed)) < 1e-9)
			table.insert(stack.pet, 0.25)
			t.expect(Multipliers.total(stack) > total, "adding a bonus never lowers the total")
		end
		t.expect(Multipliers.apply(10, { pass = { 1 }, rebirth = { 0.5 } }) == 30)
		t.expect(not pcall(Multipliers.total, { cheat = { 100 } }), "unknown source")
		t.expect(not pcall(Multipliers.total, { pet = { -1 } }), "negative bonus")
	end)

	t.test("rebirth spends, resets and counts up only when affordable", function()
		local economy = Economy.new({ "Coins", "Gems" })
		local data = { currencies = { Coins = 999, Gems = 5 } }
		t.expect(not Rebirth.perform(config, economy, "p", data))
		t.expect(data.currencies.Coins == 999 and data.rebirths == nil, "unchanged")
		data.currencies.Coins = 1200
		t.expect(Rebirth.perform(config, economy, "p", data))
		t.expect(data.rebirths == 1 and data.currencies.Coins == 0 and data.currencies.Gems == 5)
		t.expect(Rebirth.cost(config, data.rebirths) == 1500 and Rebirth.bonus(config, 1) == 0.5)
	end)

	t.test("rebirth that keeps its currency only pays the cost", function()
		local keep = {
			currency = "Gems",
			baseCost = 10,
			growth = 2,
			bonusPerRebirth = 1,
			reset = { "Coins" },
		}
		local data = { currencies = { Coins = 70, Gems = 25 } }
		t.expect(Rebirth.perform(keep, Economy.new({ "Coins", "Gems" }), "p", data))
		t.expect(data.currencies.Gems == 15 and data.currencies.Coins == 0 and data.rebirths == 1)
	end)
end
