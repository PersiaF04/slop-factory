--!strict
-- Tame HUD goals: always a next goal reachable in a couple of minutes, plus a longer one
-- (the next zone, then the full collection, then max bond), so a session never stalls.
-- Pure and display only: the client reads its synced roster copy; the server owns it.

local Rules = require("./Rules")

local Goals = {}

-- HUD strings (translated through the string table, never literals in the client).
Goals.TEXT = {
	first = "Tame your first creature",
	follow = "Set a creature to follow you",
	tame = "Next tame: %s in %s",
	level = "%s reaches Lv %d in %ds",
	zone = "Bond %d/%d to open %s",
	collect = "Tame every creature: %d/%d",
	maxed = "Bond every creature to Lv %d: %d/%d",
	release = "Release %s for +10%% bond forever",
	releaseLure = "Release %s for a free lure",
}

local function named(list: { any }, id: string): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- The short goal for `roster` (uid -> { id, bond, following? }).
function Goals.short(config: any, roster: any, blessings: number?): string
	local followers = Rules.followers({ roster = roster })
	if next(roster) == nil then
		return Goals.TEXT.first
	elseif #followers == 0 then
		return Goals.TEXT.follow
	end
	-- An untamed creature in an open zone, most common first (the quickest tame).
	local owned, bond = {}, Rules.zoneBond(config, roster, blessings or 0)
	for _, creature in roster do
		owned[creature.id] = true
	end
	local weights = {}
	for _, rarity in config.collection.rarities do
		weights[rarity.name] = rarity.weight
	end
	local best: any = nil
	for _, creature in config.collection.collectibles do
		local zone = named(config.zones, creature.zone)
		if not owned[creature.id] and zone and bond >= zone.bond then
			if not best or weights[creature.rarity] > weights[best.rarity] then
				best = creature
			end
		end
	end
	if best then
		return string.format(Goals.TEXT.tame, best.name, named(config.zones, best.zone).name)
	end
	-- A max-level creature: release it (the prestige loop).
	for _, creature in roster do
		if Rules.level(config, creature.bond) >= config.bond.maxLevel then
			local name = named(config.collection.collectibles, creature.id).name
			local capped = (blessings or 0) >= Rules.MAX_BLESSINGS
			return string.format(
				if capped then Goals.TEXT.releaseLure else Goals.TEXT.release,
				name
			)
		end
	end
	-- Otherwise the follower closest to its next level.
	local soonest, wait = nil, math.huge
	for _, uid in followers do
		local creature = roster[uid]
		local level = Rules.level(config, creature.bond)
		local seconds = (level * config.bond.perLevel - creature.bond) / config.bond.perSecond
		if level < config.bond.maxLevel and seconds < wait then
			soonest, wait = creature, seconds
		end
	end
	if soonest then
		local name = named(config.collection.collectibles, soonest.id).name
		local level = Rules.level(config, soonest.bond) + 1
		return string.format(Goals.TEXT.level, name, level, math.ceil(wait))
	end
	return Goals.TEXT.follow -- every follower is maxed: swap one for a lower-level creature
end

-- The long goal: the next locked zone, then the full collection, then every creature maxed.
function Goals.long(config: any, roster: any, blessings: number?): string
	local bond = Rules.zoneBond(config, roster, blessings or 0)
	for _, zone in config.zones do
		if bond < zone.bond then
			return string.format(Goals.TEXT.zone, math.floor(bond), zone.bond, zone.name)
		end
	end
	local owned, kinds, maxed, count = {}, 0, 0, 0
	for _, creature in roster do
		if not owned[creature.id] then
			owned[creature.id], kinds = true, kinds + 1
		end
		count += 1
		if Rules.level(config, creature.bond) >= config.bond.maxLevel then
			maxed += 1
		end
	end
	local total = #config.collection.collectibles
	if kinds < total then
		return string.format(Goals.TEXT.collect, kinds, total)
	end
	return string.format(Goals.TEXT.maxed, config.bond.maxLevel, maxed, count)
end

-- Both goals on two lines, for the HUD label.
function Goals.hud(config: any, roster: any, blessings: number?): string
	return `{Goals.short(config, roster, blessings)}\n{Goals.long(config, roster, blessings)}`
end

return Goals
