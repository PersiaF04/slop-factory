--!strict
-- Gate for paid random items (eggs, rolls, luck boosts, rolls paid with Robux-bought soft
-- currency), which some players may not buy (some regions, UK under-18s). PolicyService
-- decides per player; a failed lookup counts as restricted (fail closed) and is not cached.
-- Restricted players get a deterministic alternative: buy the item they choose, at a price
-- equal to what it costs on average through rolls.

local Collectibles = require("./Collectibles")

-- PolicyService:GetPolicyInfoForPlayerAsync in game; a fake in tests.
export type Lookup = (player: any) -> any

local RandomPolicy = {}

function RandomPolicy.new(lookup: Lookup)
	local cache: { [any]: boolean } = {}
	local self = {}

	function self.restricted(player: any): boolean
		if cache[player] == nil then
			local ok, info = pcall(lookup, player)
			if not ok or type(info) ~= "table" then
				return true
			end
			cache[player] = info.ArePaidRandomItemsRestricted ~= false
		end
		return cache[player]
	end

	-- Call from PlayerRemoving.
	function self.forget(player: any)
		cache[player] = nil
	end

	return self
end

-- Direct price of one collectible: the roll cost divided by its chance, rounded up.
function RandomPolicy.directPrice(
	collection: Collectibles.Collection,
	id: string,
	rollCost: number
): number?
	local item = collection.byId[id]
	if not item then
		return nil
	end
	local weight = 0
	for _, rarity in collection.rarities do
		weight = if rarity.name == item.rarity then rarity.weight else weight
	end
	local chance = weight / collection.totalWeight / #collection.byRarity[item.rarity]
	return math.ceil(rollCost / chance - 1e-9)
end

-- One paid roll, or its deterministic alternative: unrestricted players get `roll()`;
-- restricted players get `choice` if it is a known collectible, and never a roll.
-- Returns the collectible id and the price to charge in the roll's currency.
function RandomPolicy.purchase(
	restricted: boolean,
	collection: Collectibles.Collection,
	rollCost: number,
	choice: string?,
	roll: () -> string
): (string?, number)
	if not restricted then
		return roll(), rollCost
	end
	local price = if choice then RandomPolicy.directPrice(collection, choice, rollCost) else nil
	if not price then
		return nil, 0
	end
	return choice, price :: number
end

return RandomPolicy
