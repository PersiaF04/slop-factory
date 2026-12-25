--!strict
-- Pure tame rules: which creatures spawn in a zone and the taming meter.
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

return Rules
