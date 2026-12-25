--!strict
-- Data-driven collectibles (characters, pets) from the game spec, and weighted rarity rolls.
--   rarities:     { { name, weight } }            -- weight > 0, relative odds
--   collectibles: { { id, name, rarity, value, bonus?, paid? } } -- value: trade checks; bonus: when equipped
--   paid: bought with Robux, so trading it needs IsPaidItemTradingAllowed

export type Collectible = {
	id: string,
	name: string,
	rarity: string,
	value: number,
	bonus: number?,
	paid: boolean?,
}
export type Collection = {
	byId: { [string]: Collectible },
	byRarity: { [string]: { Collectible } },
	rarities: { { name: string, weight: number } },
	totalWeight: number,
}

local Collectibles = {}

function Collectibles.new(spec: any): Collection
	local byId: { [string]: Collectible } = {}
	local byRarity: { [string]: { Collectible } } = {}
	local totalWeight = 0
	for _, rarity in spec.rarities do
		assert(
			type(rarity.name) == "string" and byRarity[rarity.name] == nil,
			"rarity names must be unique"
		)
		assert(
			type(rarity.weight) == "number" and rarity.weight > 0 and rarity.weight < math.huge,
			"bad weight"
		)
		byRarity[rarity.name] = {}
		totalWeight += rarity.weight
	end
	for _, item in spec.collectibles do
		assert(
			type(item.id) == "string" and byId[item.id] == nil,
			`duplicate collectible {item.id}`
		)
		assert(byRarity[item.rarity], `{item.id}: unknown rarity {item.rarity}`)
		assert(type(item.value) == "number" and item.value >= 0, `{item.id}: bad value`)
		assert(
			item.bonus == nil or (type(item.bonus) == "number" and item.bonus >= 0),
			`{item.id}: bad bonus`
		)
		byId[item.id] = item
		table.insert(byRarity[item.rarity], item)
	end
	for name, items in byRarity do
		assert(#items > 0, `rarity {name} has no collectibles`)
	end
	return { byId = byId, byRarity = byRarity, rarities = spec.rarities, totalWeight = totalWeight }
end

-- Picks a rarity by weight, then a collectible within it uniformly. `random` returns a
-- number in [0, 1) from server-side RNG (Random.new():NextNumber() in game); never client input.
function Collectibles.roll(collection: Collection, random: () -> number): Collectible
	local pick = random() * collection.totalWeight
	local chosen = collection.rarities[#collection.rarities]
	for _, rarity in collection.rarities do
		if pick < rarity.weight then
			chosen = rarity
			break
		end
		pick -= rarity.weight
	end
	local items = collection.byRarity[chosen.name]
	return items[math.min(#items, math.floor(random() * #items) + 1)]
end

return Collectibles
