local Collectibles = require("../packages/framework/src/Collectibles")
local RandomPolicy = require("../packages/framework/src/RandomPolicy")

local collection = Collectibles.new({
	rarities = { { name = "Common", weight = 75 }, { name = "Legendary", weight = 25 } },
	collectibles = {
		{ id = "pebble", name = "Pebble", rarity = "Common", value = 1 },
		{ id = "moss", name = "Moss", rarity = "Common", value = 1 },
		{ id = "nova", name = "Nova", rarity = "Legendary", value = 100 },
	},
})

return function(t)
	t.test("policy lookups are cached, and failures fail closed without caching", function()
		local calls, answers = 0, { a = { ArePaidRandomItemsRestricted = false } }
		local policy = RandomPolicy.new(function(player)
			calls += 1
			if player == "down" then
				error("PolicyService unavailable")
			end
			return answers[player] or { ArePaidRandomItemsRestricted = true }
		end)
		t.expect(not policy.restricted("a") and not policy.restricted("a") and calls == 1)
		t.expect(
			policy.restricted("uk_minor")
				and policy.restricted("down")
				and policy.restricted("down")
		)
		t.expect(calls == 4, "the failed lookup is asked again")
		answers.blank = {}
		t.expect(policy.restricted("blank"), "missing field counts as restricted")
		policy.forget("a")
		t.expect(not policy.restricted("a") and calls == 6)
	end)

	t.test("direct prices equal the average cost through rolls", function()
		t.expect(RandomPolicy.directPrice(collection, "pebble", 300) == 800, "chance 3/8")
		t.expect(RandomPolicy.directPrice(collection, "nova", 300) == 1200, "chance 1/4")
		t.expect(RandomPolicy.directPrice(collection, "ghost", 300) == nil)
	end)

	t.test("restricted players never roll: they buy what they choose", function()
		local rolled = 0
		local function roll()
			rolled += 1
			return "nova"
		end
		local id, price = RandomPolicy.purchase(false, collection, 300, "pebble", roll)
		t.expect(id == "nova" and price == 300 and rolled == 1, "unrestricted: a normal roll")
		id, price = RandomPolicy.purchase(true, collection, 300, "pebble", roll)
		t.expect(id == "pebble" and price == 800 and rolled == 1)
		t.expect(RandomPolicy.purchase(true, collection, 300, nil, roll) == nil and rolled == 1)
		t.expect(RandomPolicy.purchase(true, collection, 300, "ghost", roll) == nil and rolled == 1)
	end)
end
