--!strict
-- Pure rng rules: rolls with a pity counter. data.dry counts rolls in a row below the pity
-- rarity. Shared by server and client (display only there).

local Rules = {}

-- Position of a rarity in the spec's list (1 is the most common).
function Rules.rank(config: any, rarity: string): number
	for index, entry in config.collection.rarities do
		if entry.name == rarity then
			return index
		end
	end
	error(`unknown rarity {rarity}`)
end

-- The pity roll's pool as a Collectibles spec: the pity rarity and every rarer one.
-- pity.after must be a whole number of rolls (1 would make every roll a pity roll).
function Rules.pitySpec(config: any): any
	local after = config.pity.after
	assert(type(after) == "number" and after >= 1 and after % 1 == 0, "bad pity.after")
	local floor = Rules.rank(config, config.pity.rarity)
	local rarities, items = {}, {}
	for index, rarity in config.collection.rarities do
		if index >= floor then
			table.insert(rarities, rarity)
		end
	end
	for _, item in config.collection.collectibles do
		if Rules.rank(config, item.rarity) >= floor then
			table.insert(items, item)
		end
	end
	return { rarities = rarities, collectibles = items }
end

-- One roll. `pools` = { all, pity } Collections (Collectibles.new of the collection and of
-- Rules.pitySpec); `draw(pool)` rolls one with server RNG and luck (Odds.roll). The roll
-- that would make data.dry reach pity.after draws from the pity pool; any result at or
-- above the pity rarity resets the counter. The item joins the collection index
-- (data.index[id] = times rolled).
function Rules.roll(config: any, pools: any, data: any, draw: (pool: any) -> any): any
	local pool = if data.dry + 1 >= config.pity.after then pools.pity else pools.all
	local item = draw(pool)
	if Rules.rank(config, item.rarity) >= Rules.rank(config, config.pity.rarity) then
		data.dry = 0
	else
		data.dry += 1
	end
	data.index[item.id] = (data.index[item.id] or 0) + 1
	return item
end

-- Defaults for a new save.
function Rules.defaults(): { [string]: any }
	return { index = {}, dry = 0 }
end

return Rules
