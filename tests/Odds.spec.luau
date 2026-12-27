local Collectibles = require("../packages/framework/src/Collectibles")
local Odds = require("../packages/framework/src/Odds")

local RARITIES = {
	{ name = "Common", weight = 70 },
	{ name = "Rare", weight = 25 },
	{ name = "Mythic", weight = 5 },
}

local function sum(rows): number
	local total = 0
	for _, row in rows do
		total += row.hundredths
	end
	return total
end

return function(t)
	t.test("odds rows are labelled and add up to exactly 100%", function()
		local rows = Odds.rows(Odds.weights(RARITIES, 1))
		t.expect(rows[1].text == "Common 70.00%" and rows[3].text == "Mythic 5.00%")
		local thirds = Odds.rows({
			{ name = "A", weight = 1 },
			{ name = "B", weight = 1 },
			{ name = "C", weight = 1 },
		})
		t.expect(
			sum(thirds) == 10000 and thirds[1].text == "A 33.34%" and thirds[3].text == "C 33.33%"
		)
		local odd = Odds.rows({
			{ name = "A", weight = 7 },
			{ name = "B", weight = 3 },
			{ name = "C", weight = 0.01 },
		})
		t.expect(sum(odd) == 10000 and odd[3].text == "C 0.10%", odd[3].text)
	end)

	t.test("a real weight under a hundredth shows <0.01%, never a fake 0.00%", function()
		local rows = Odds.rows({
			{ name = "A", weight = 100 },
			{ name = "Impossible", weight = 0.0001 },
		})
		t.expect(rows[2].text == "Impossible <0.01%", rows[2].text)
		t.expect(sum(rows) == 10000, "rows still total 100.00%")
		local zero = Odds.rows({ { name = "A", weight = 100 }, { name = "B", weight = 0 } })
		t.expect(zero[2].text == "B 0.00%", "a true zero weight keeps 0.00%")
	end)

	t.test("a luck boost raises every rarity but the most common, and the UI shows it", function()
		local rows = Odds.rows(Odds.weights(RARITIES, 2))
		t.expect(sum(rows) == 10000)
		t.expect(rows[1].text == "Common 53.85%" and rows[3].text == "Mythic 7.69%", rows[1].text)
		t.expect(
			not pcall(Odds.weights, RARITIES, 0.5) and not pcall(Odds.weights, RARITIES, math.huge)
		)
	end)

	t.test("rolls follow the boosted odds the UI shows", function()
		local collection = Collectibles.new({
			rarities = RARITIES,
			collectibles = {
				{ id = "pebble", name = "Pebble", rarity = "Common", value = 1 },
				{ id = "ember", name = "Ember", rarity = "Rare", value = 10 },
				{ id = "nova", name = "Nova", rarity = "Mythic", value = 100 },
			},
		})
		math.randomseed(93)
		local counts, n = { Common = 0, Rare = 0, Mythic = 0 }, 100000
		for _ = 1, n do
			counts[Odds.roll(collection, 2, math.random).rarity] += 1
		end
		for _, row in Odds.rows(Odds.weights(RARITIES, 2)) do
			local expected = n * row.hundredths / 10000
			t.expect(
				math.abs(counts[row.name] - expected) < n * 0.01,
				`{row.name}: {counts[row.name]}`
			)
		end
	end)
end
