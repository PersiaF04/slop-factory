--!strict
-- Glow (#1143, change 12 of #1131): which world things wear one of the pooled Highlights (at
-- most FxPool.BUDGET.highlight = 5, their Adornee swapped as the player moves): rare critters,
-- and chests the player can claim right now. Pure: client/WorldGlow measures and draws; the
-- server publishes which obby chests (ObbyReady) and mesa chests (MesaReady, by each chest's
-- `Mesa` index) are off their cooldown. Rewards stay the server's.
local Glow = {}

-- Is collectible `id` rare enough to glow: one of the top two tiers of three or more, the top
-- one of two, none of one. `collection` is the inventory's (EventEgg.collection: the spec's pets
-- plus the event critters). Kite Rush (Common, Rare, Legendary, Mythic) glows its top two.
function Glow.rare(collection: any, id: string): boolean
	local rarities, rarity = collection.rarities or {}, nil
	for _, c in collection.collectibles or {} do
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

-- A ready list for the client (ObbyReady: obby zone ids; MesaReady: mesa chest indexes): every
-- key whose `left(key)` (the server's seconds until that chest pays again) is up, sorted and
-- comma-joined so the attribute only changes when one does.
function Glow.ready(keys: { any }, left: (key: any) -> number): string
	local up = {}
	for _, key in keys do
		if left(key) <= 0 then
			table.insert(up, key)
		end
	end
	table.sort(up)
	return table.concat(up, ",")
end

return Glow
