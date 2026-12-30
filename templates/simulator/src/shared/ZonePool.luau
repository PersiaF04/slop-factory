--!strict
-- ZonePool (#1756): the egg and critters of a generated zone's tier. Tiers run EPISODE zones,
-- the same bands as ZoneGen's landmarks, and the landmark closing a tier names its egg and
-- gives it its biome's and tint's critters (Rules.eggPool of each, so `global` stays in and
-- `exclusive` out). Deeper tiers pay more (the spec's last egg-to-zone price ratio on the
-- tier's first zone), roll with more luck and hatch stronger critters (`power`, which an
-- inventory item carries). Pure: zone n always has the same pool. Collectibles.new takes it.
local Rules = require("./Rules")
local ZoneGen = require("./ZoneGen")

local ZonePool = {}

ZonePool.LUCK = { step = 0.1, max = 3 } -- extra Odds.roll luck per tier, and its cap
ZonePool.POWER = 0.25 -- each tier's critters are this much stronger than the spec's
ZonePool.TEXT = table.freeze({ egg = "%s Egg" }) -- the tier's landmark's name

-- Zone n's tier: 1 for the band holding the first generated zone, 0 at or before the spec's.
function ZonePool.tier(config: any, n: number): number
	local E = ZoneGen.EPISODE
	return if n > #config.zones then (n - 1) // E + 1 - #config.zones // E else 0
end

-- The egg sold in generated zone n's tier (nil for a spec zone): its id is the landmark's.
function ZonePool.egg(config: any, n: number): any?
	local tier = ZonePool.tier(config, n)
	local band = (n - 1) // ZoneGen.EPISODE
	local landmark = ZoneGen.zone(config, (band + 1) * ZoneGen.EPISODE)
	local first = ZoneGen.zone(config, math.max(band * ZoneGen.EPISODE + 1, #config.zones + 1))
	if tier > 0 and landmark and first then
		local zones, eggs = config.zones, Rules.eggs(config)
		local ratio = eggs[#eggs].cost / math.max(zones[#zones].cost, 1)
		return {
			id = landmark.id,
			name = string.format(ZonePool.TEXT.egg, landmark.name),
			cost = math.min(first.cost * ratio, ZoneGen.CAP),
			currency = config.egg.currency,
			tier = tier,
			luck = math.min(tier * ZonePool.LUCK.step, ZonePool.LUCK.max),
			biome = landmark.biome,
			tint = landmark.tint,
		}
	end
	return nil
end

-- What generated zone n's egg hatches: its biome's and tint's critters, each `power` scaled by
-- the tier, and only the rarities they use, in the spec's order. Nil for a spec zone.
function ZonePool.pool(config: any, n: number): any?
	local egg = ZonePool.egg(config, n)
	if not egg then
		return nil
	end
	local items, seen, used = {}, {}, {}
	for _, from in { egg.biome, egg.tint } do
		for _, item in Rules.eggPool(config, from).collectibles do
			if not seen[item.id] then
				local copy = table.clone(item)
				copy.power = (item.bonus or 0) * (1 + ZonePool.POWER * egg.tier)
				seen[item.id], used[item.rarity] = true, true
				table.insert(items, copy)
			end
		end
	end
	local rarities = {}
	for _, rarity in config.collection.rarities do
		if used[rarity.name] then
			table.insert(rarities, rarity)
		end
	end
	return { rarities = rarities, collectibles = items }
end

return table.freeze(ZonePool)
