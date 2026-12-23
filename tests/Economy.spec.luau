local Economy = require("../packages/framework/src/Economy")

local function delta(currency, amount)
	return { currency = currency, amount = amount, reason = "test" }
end

return function(t)
	t.test("property: random deltas never overdraw and balances match accepted sums", function()
		math.randomseed(1234)
		local economy = Economy.new({ "Coins", "Gems" })
		local data, expected = {}, { Coins = 0, Gems = 0 }
		for _ = 1, 2000 do
			local currency = if math.random() < 0.5 then "Coins" else "Gems"
			local amount = math.random(-50, 60)
			local ok = economy:apply("p", data, delta(currency, amount))
			t.expect(
				ok == (expected[currency] + amount >= 0),
				"accepts exactly the affordable deltas"
			)
			if ok then
				expected[currency] += amount
			end
			t.expect(economy:balance(data, currency) == expected[currency])
			t.expect(economy:balance(data, currency) >= 0)
		end
	end)

	t.test("rejects malformed deltas without changing balances", function()
		local economy = Economy.new({ "Coins" })
		local data = { currencies = { Coins = 10 } }
		for _, amount in { 0 / 0, math.huge, -math.huge, 1.5, "5" :: any } do
			t.expect(not economy:apply("p", data, delta("Coins", amount)), `accepted {amount}`)
		end
		t.expect(not economy:apply("p", data, delta("Robux", 1)), "unknown currency")
		t.expect(economy:balance(data, "Coins") == 10)
	end)

	t.test("applyAll is all or nothing and reports each change", function()
		local changes = {}
		local economy = Economy.new({ "Coins", "Gems" }, function(owner, currency, balance)
			table.insert(changes, `{owner}:{currency}={balance}`)
		end)
		local data = { currencies = { Coins = 100, Gems = 1 } }
		t.expect(not economy:applyAll("p", data, { delta("Coins", -50), delta("Gems", -2) }))
		t.expect(data.currencies.Coins == 100 and #changes == 0, "nothing applied")
		t.expect(
			not economy:applyAll("p", data, { delta("Coins", -60), delta("Coins", -60) }),
			"summed"
		)
		t.expect(economy:applyAll("p", data, { delta("Coins", -50), delta("Gems", -1) }))
		t.expect(changes[1] == "p:Coins=50" and changes[2] == "p:Gems=0")
		t.expect(economy:canAfford(data, "Coins", 50) and not economy:canAfford(data, "Coins", 51))
	end)
end
