--!strict
-- Rpg dungeons and what Robux buys: entry (free on a cooldown, or a Dungeon Key), the boss
-- chest, Revive and Dungeon Key grants (applied once per receipt by Monetization) and the
-- pass perks. Server only; times are os.time() so cooldowns hold across servers.

local Dungeon = {}

local function find(config: any, id: any): any
	for _, dungeon in config.dungeons do
		if dungeon.id == id then
			return dungeon
		end
	end
	return nil
end

-- Enters a dungeon: free when its cooldown is over, else spends a key. Returns how.
function Dungeon.enter(config: any, data: any, id: any, now: number): (boolean, string)
	local dungeon = find(config, id)
	if dungeon == nil then
		return false, "unknown"
	end
	if data.level < dungeon.level then
		return false, "level"
	end
	if now >= (data.dungeons[id] or 0) then
		data.dungeons[id] = now + dungeon.cooldown
		return true, "free"
	end
	if data.keys > 0 then
		data.keys -= 1
		return true, "key"
	end
	return false, "cooldown"
end

-- The chest's gear spec (a Collectibles spec): its rarity tier and every rarer one.
function Dungeon.chestSpec(config: any, dungeon: any): any
	local floor
	for index, rarity in config.gear.rarities do
		floor = if rarity.name == dungeon.chest.rarity then index else floor
	end
	assert(floor, `unknown chest rarity {dungeon.chest.rarity}`)
	local rarities, items, rank = {}, {}, {}
	for index, rarity in config.gear.rarities do
		rank[rarity.name] = index
		if index >= floor then
			table.insert(rarities, rarity)
		end
	end
	for _, item in config.gear.collectibles do
		if rank[item.rarity] >= floor then
			table.insert(items, item)
		end
	end
	return { rarities = rarities, collectibles = items }
end

-- The boss chest: `draw()` rolls once from the chest Collection with server RNG. A run
-- entered with a key is a paid random item (#93): a restricted player (RandomPolicy) gets
-- `pick`, a chest item they chose and the server checked, in place of every roll.
function Dungeon.chest(dungeon: any, draw: () -> any, pick: any?): { any }
	local loot = {}
	for _ = 1, dungeon.chest.rolls do
		table.insert(loot, if pick then pick else draw())
	end
	return loot
end

-- Product grants: return true once applied to `data` (Monetization saves, then confirms).
function Dungeon.grantKey(data: any): boolean
	data.keys += 1
	return true
end

function Dungeon.grantRevive(data: any): boolean
	data.revives += 1
	return true
end

-- Spends a bought revive when the character is down; false when there is none.
function Dungeon.useRevive(data: any): boolean
	if data.revives < 1 then
		return false
	end
	data.revives -= 1
	return true
end

-- Pass perks for a player: `owns(passId)` is the framework Passes lookup.
function Dungeon.perks(config: any, owns: (number) -> boolean): any
	local perks = { xp = 1, capacity = config.gear.capacity }
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			perks.xp *= pass.perk.xp or 1
			perks.capacity += pass.perk.capacity or 0
		end
	end
	return perks
end

return Dungeon
