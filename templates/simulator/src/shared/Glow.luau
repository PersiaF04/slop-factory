--!strict
-- Glow (#1143, change 12 of #1131): which world things wear one of the pooled Highlights (at
-- most FxPool.BUDGET.highlight = 5, their Adornee swapped as the player moves): rare critters,
-- and chests the player can claim right now. Pure: client/WorldGlow measures and draws, the
-- server only publishes which obby chests are off cooldown (ObbyReady); rewards stay its own.
local Glow = {}

Glow.RANGE = 80 -- studs from the player; a glow further off is noise
Glow.MAX = 5

-- Is collectible `id` rare enough to glow: one of the top two tiers of three or more, the top
-- one of two, none of one. Kite Rush (Common, Rare, Legendary, Mythic) glows its top two.
function Glow.rare(config: any, id: string): boolean
	local rarities = config.collection and config.collection.rarities or {}
	local rarity
	for _, c in config.collection and config.collection.collectibles or {} do
		if c.id == id then
			rarity = c.rarity
			break
		end
	end
	for rank, r in rarities do
		if r.name == rarity then
			return rank >= math.max(#rarities - 1, 2)
		end
	end
	return false
end

-- The ObbyReady attribute: every zone in `chests` (zone id -> chest) whose chest `ready(zone)`
-- would pay now, sorted and comma-joined so it only changes when one does.
function Glow.ready(chests: { [string]: any }, ready: (zone: string) -> boolean): string
	local zones = {}
	for zone in chests do
		if ready(zone) then
			table.insert(zones, zone)
		end
	end
	table.sort(zones)
	return table.concat(zones, ",")
end

-- Up to `max` (default MAX) of the candidates (thing -> distance), nearest first, within RANGE.
-- Ties break by `order` (thing -> number) so the pick is stable frame to frame.
function Glow.pick(dist: { [any]: number }, order: { [any]: number }, max: number?): { any }
	local near = {}
	for thing, d in dist do
		if d <= Glow.RANGE then
			table.insert(near, thing)
		end
	end
	table.sort(near, function(a, b)
		if dist[a] ~= dist[b] then
			return dist[a] < dist[b]
		end
		return (order[a] or 0) < (order[b] or 0)
	end)
	local cap = math.min(max or Glow.MAX, Glow.MAX)
	for i = #near, cap + 1, -1 do
		near[i] = nil
	end
	return near
end

return Glow
