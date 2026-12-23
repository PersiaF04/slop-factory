local Collectibles = require("../packages/framework/src/Collectibles")

local function spec()
	return {
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Mythic", weight = 5 },
		},
		collectibles = {
			{ id = "pebble_pup", name = "Pebble Pup", rarity = "Common", value = 1 },
			{ id = "moss_mole", name = "Moss Mole", rarity = "Common", value = 1 },
			{ id = "ember_fox", name = "Ember Fox", rarity = "Rare", value = 10 },
			{ id = "nova_owl", name = "Nova Owl", rarity = "Mythic", value = 100 },
		},
	}
end

return function(t)
	t.test("roll distribution matches rarity weights", function()
		math.randomseed(2024)
		local collection = Collectibles.new(spec())
		local counts, items, n = { Common = 0, Rare = 0, Mythic = 0 }, {}, 100000
		for _ = 1, n do
			local item = Collectibles.roll(collection, math.random)
			counts[item.rarity] += 1
			items[item.id] = (items[item.id] or 0) + 1
		end
		for _, rarity in collection.rarities do
			local expected = n * rarity.weight / collection.totalWeight
			-- within 5 standard deviations of the binomial expectation
			local sd = math.sqrt(expected * (1 - rarity.weight / collection.totalWeight))
			t.expect(
				math.abs(counts[rarity.name] - expected) < 5 * sd,
				`{rarity.name}: {counts[rarity.name]}`
			)
		end
		t.expect(
			math.abs(items.pebble_pup - items.moss_mole) < 0.05 * counts.Common,
			"uniform within rarity"
		)
	end)

	t.test("edge randoms stay in range", function()
		local collection = Collectibles.new(spec())
		t.expect(Collectibles.roll(collection, function()
			return 0
		end).id == "pebble_pup")
		t.expect(Collectibles.roll(collection, function()
			return 0.9999999
		end).id == "nova_owl")
	end)

	t.test("rejects invalid specs", function()
		for i, mutate in
			{
				function(s)
					s.rarities[1].weight = 0
				end,
				function(s)
					s.collectibles[2].id = "pebble_pup"
				end,
				function(s)
					s.collectibles[3].rarity = "Legendary"
				end,
				function(s)
					table.insert(s.rarities, { name = "Empty", weight = 1 })
				end,
			}
		do
			local s = spec()
			mutate(s)
			t.expect(not pcall(Collectibles.new, s), `case {i} accepted`)
		end
	end)
end
