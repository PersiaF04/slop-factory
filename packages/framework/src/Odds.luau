--!strict
-- Odds for a roll source, from the rarity weights of its collection (see Collectibles).
-- One table drives both the roll and the in-game Odds UI, so players see exactly the odds
-- they get, luck boosts included. `luck` (>= 1) multiplies the weight of every rarity but
-- the first, which is the most common one.

local Collectibles = require("./Collectibles")

export type Row = { name: string, hundredths: number, text: string }

local Odds = {}

-- The rarity weights with a luck boost applied.
function Odds.weights(rarities: { { name: string, weight: number } }, luck: number): { any }
	assert(type(luck) == "number" and luck >= 1 and luck < math.huge, "luck must be >= 1")
	local boosted = {}
	for index, rarity in rarities do
		local weight = if index == 1 then rarity.weight else rarity.weight * luck
		table.insert(boosted, { name = rarity.name, weight = weight })
	end
	return boosted
end

-- Odds UI rows in hundredths of a percent, rounded so they always add up to exactly 100.00%
-- (largest remainder; ties go to the earlier rarity).
function Odds.rows(weights: { any }): { Row }
	local total = 0
	for _, rarity in weights do
		total += rarity.weight
	end
	local rows, order, given = {}, {}, 0
	for index, rarity in weights do
		local exact = rarity.weight / total * 10000
		rows[index] = { name = rarity.name, hundredths = math.floor(exact), text = "" }
		order[index] = { index = index, remainder = exact - math.floor(exact) }
		given += rows[index].hundredths
	end
	table.sort(order, function(a, b)
		return a.remainder > b.remainder or (a.remainder == b.remainder and a.index < b.index)
	end)
	for i = 1, 10000 - given do
		local row = rows[order[i].index]
		row.hundredths += 1
	end
	for index, row in rows do
		-- A real weight can still floor to 0.00% (the one-in-a-million, #888): say so honestly.
		row.text = if row.hundredths == 0 and weights[index].weight > 0
			then `{row.name} <0.01%`
			else string.format(
				"%s %d.%02d%%",
				row.name,
				row.hundredths // 100,
				row.hundredths % 100
			)
	end
	return rows
end

-- Rolls like Collectibles.roll, but with the luck-boosted weights shown in the Odds UI.
-- `random` returns a number in [0, 1) from server-side RNG.
function Odds.roll(
	collection: Collectibles.Collection,
	luck: number,
	random: () -> number
): Collectibles.Collectible
	local weights = Odds.weights(collection.rarities, luck)
	local total = 0
	for _, rarity in weights do
		total += rarity.weight
	end
	local pick = random() * total
	local chosen = weights[#weights]
	for _, rarity in weights do
		if pick < rarity.weight then
			chosen = rarity
			break
		end
		pick -= rarity.weight
	end
	local items = collection.byRarity[chosen.name]
	return items[math.min(#items, math.floor(random() * #items) + 1)]
end

return Odds
