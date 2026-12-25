--!strict
-- Pure tame rules: which creatures spawn in a zone, the taming meter, tame attempts and the
-- roster. data.roster[uid] = { id, bond } for every tamed creature.
-- Shared by server and client (the client only uses them for display).

local Rules = {}

-- A zone's spawn table as a Collectibles spec: its creatures, and only the rarities they use
-- (weights kept), so Collectibles.new(Rules.zoneSpec(...)) rolls a zone's wild spawns.
function Rules.zoneSpec(config: any, zoneId: string): any
	local creatures, used = {}, {}
	for _, creature in config.collection.collectibles do
		if creature.zone == zoneId then
			table.insert(creatures, creature)
			used[creature.rarity] = true
		end
	end
	local rarities = {}
	for _, rarity in config.collection.rarities do
		if used[rarity.name] then
			table.insert(rarities, rarity)
		end
	end
	return { rarities = rarities, collectibles = creatures }
end

-- Free roll sources for the odds gate: each zone's wild spawns.
function Rules.rollSources(config: any): { any }
	local sources = {}
	for _, zone in config.zones do
		local spec = Rules.zoneSpec(config, zone.id)
		table.insert(sources, { name = zone.name, rarities = spec.rarities, paid = false })
	end
	return sources
end

-- Meter position in [0, 1] after `elapsed` seconds: a triangle wave, 0 -> 1 -> 0 per period.
function Rules.meter(config: any, elapsed: number): number
	local phase = (elapsed % config.taming.period) / config.taming.period
	return 1 - math.abs(2 * phase - 1)
end

-- Width of the winning band at the top of the meter for a rarity; `bonus` widens it
-- (the faster-taming pass), never past the whole meter.
function Rules.window(config: any, rarity: string, bonus: number): number
	return math.min(1, (config.taming.windows[rarity] or 0) * (1 + bonus))
end

-- Stopping the meter at `elapsed` tames when it is inside the band. The meter moves at a
-- steady speed, so a stop at a random moment wins with probability Rules.window.
function Rules.stops(config: any, rarity: string, elapsed: number, bonus: number): boolean
	local window = Rules.window(config, rarity, bonus)
	return window > 0 and Rules.meter(config, elapsed) >= 1 - window
end

-- Owned pass perks (`owns(passId)`): extra roster slots and the taming window bonus.
function Rules.perks(config: any, owns: (passId: number) -> boolean): (number, number)
	local slots, bonus = 0, 0
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			slots += pass.perk.rosterSlots or 0
			bonus += pass.perk.tameBonus or 0
		end
	end
	return slots, bonus
end

function Rules.rosterSize(data: any): number
	local count = 0
	for _ in data.roster do
		count += 1
	end
	return count
end

-- One tame attempt on `creature`, its meter stopped `elapsed` seconds after it started
-- (server clock). Refused while the roster is full or during a miss cooldown; a lure, when
-- the player has one, is spent for a sure tame. A miss starts the cooldown, so spamming the
-- remote can't farm tames. Returns the new roster uid.
function Rules.tame(
	config: any,
	data: any,
	creature: any,
	elapsed: number,
	now: number,
	perks: { slots: number, bonus: number }
): (string?, string)
	if Rules.rosterSize(data) >= config.roster.slots + perks.slots then
		return nil, "roster full"
	elseif now < data.cooldownUntil then
		return nil, "cooling down"
	elseif data.lures > 0 then
		data.lures -= 1
	elseif not Rules.stops(config, creature.rarity, elapsed, perks.bonus) then
		data.cooldownUntil = now + config.taming.cooldown
		return nil, "missed"
	end
	data.nextUid += 1
	local uid = `c{data.nextUid}`
	data.roster[uid] = { id = creature.id, bond = 0 }
	return uid, "tamed"
end

-- The Taming Lure product's action.
function Rules.grantLure(data: any): boolean
	data.lures += 1
	return true
end

-- Defaults for a new save.
function Rules.defaults(): { [string]: any }
	return { roster = {}, nextUid = 0, lures = 0, cooldownUntil = 0 }
end

return Rules
