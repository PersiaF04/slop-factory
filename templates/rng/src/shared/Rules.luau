--!strict
-- Pure rng rules: published "1 in N" odds, luck stacking with a cap, and rolls with a pity
-- counter. data.dry counts rolls in a row below the pity rarity; data.potions holds the
-- expiry times of active luck potions. Shared by server and client (display only there).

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

-- "1 in N" rows for the in-game odds board, from (luck-boosted) weights.
function Rules.oneIn(weights: { any }): { { name: string, n: number, text: string } }
	local total = 0
	for _, rarity in weights do
		total += rarity.weight
	end
	local rows = {}
	for _, rarity in weights do
		local n = math.max(1, math.floor(total / rarity.weight + 0.5))
		table.insert(rows, { name = rarity.name, n = n, text = `{rarity.name} 1 in {n}` })
	end
	return rows
end

-- Current luck: 1 plus every unexpired potion's bonus, times owned luck passes, capped.
-- Expired potions are dropped from data.potions.
function Rules.luck(config: any, data: any, now: number, owns: (passId: number) -> boolean): number
	local active = {}
	for _, expiry in data.potions do
		if expiry > now then
			table.insert(active, expiry)
		end
	end
	data.potions = active
	local luck = 1 + #active * config.luck.potion.bonus
	for _, pass in config.monetization.passes do
		if owns(pass.id) and pass.perk.luck then
			luck *= pass.perk.luck
		end
	end
	return math.min(config.luck.max, luck)
end

-- The Luck Potion product's action: one more potion, running from `now`.
function Rules.grantPotion(config: any, data: any, now: number): boolean
	table.insert(data.potions, now + config.luck.potion.seconds)
	return true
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

-- Rolls are free (no currency), so the roll source is not a paid random item.
function Rules.rollSources(config: any): { any }
	return { { name = config.name, rarities = config.collection.rarities, paid = false } }
end

-- A player may roll again once roll.seconds have passed since `last` (server clock).
function Rules.ready(config: any, last: number?, now: number): boolean
	return last == nil or now - last >= config.roll.seconds
end

-- Auto Roll is on when the player owns a pass with perk.autoRoll and has switched it on.
function Rules.autoRolls(config: any, on: boolean, owns: (passId: number) -> boolean): boolean
	for _, pass in config.monetization.passes do
		if on and pass.perk.autoRoll and owns(pass.id) then
			return true
		end
	end
	return false
end

-- Defaults for a new save.
function Rules.defaults(): { [string]: any }
	return { index = {}, dry = 0, potions = {} }
end

return Rules
