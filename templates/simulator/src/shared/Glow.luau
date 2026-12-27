--!strict
-- Glow (#1143, change 12 of #1131): which world things wear one of the pooled Highlights (at
-- most FxPool.BUDGET.highlight = 5, their Adornee swapped as the player moves): rare critters,
-- and chests the player can claim right now. Pure: client/WorldGlow measures and draws; the
-- server publishes which obby chests (ObbyReady) and mesa chests (MesaReady, by each chest's
-- `Mesa` index) are off their cooldown. Rewards stay the server's.
local Glow = {}

Glow.RANGE = 80 -- studs from the player; a glow further off is noise
Glow.MAX = 5

-- Is collectible `id` rare enough to glow: one of the top two tiers of three or more, the top
-- one of two, none of one. `collection` is the inventory's (EventEgg.collection: the spec's pets
-- plus the event critters). Kite Rush (Common, Rare, Legendary, Mythic) glows its top two.
-- A jackpot tier held only by `global` critters (the one-in-a-million, #888) glows too and sits
-- above the ladder: it doesn't push the regular top two down.
function Glow.rare(collection: any, id: string): boolean
	local rarities, rarity, jackpot = collection.rarities or {}, nil, {}
	local natives = {}
	for _, c in collection.collectibles or {} do
		if c.id == id then
			rarity = c.rarity
		end
		if (c :: any).global then
			jackpot[c.rarity] = true
		else
			natives[c.rarity] = true
		end
	end
	if rarity and jackpot[rarity] and not natives[rarity] then
		return true
	end
	local ladder = {}
	for _, r in rarities do
		if natives[r.name] or not jackpot[r.name] then
			table.insert(ladder, r.name)
		end
	end
	for rank, name in ladder do
		if name == rarity then
			return rank >= math.max(#ladder - 1, 2)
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

-- What changes between the glows lit now (thing -> Highlight) and the things `picked`: the
-- Highlights to hand back, and the picked things still without one, nearest first.
function Glow.swap(lit: { [any]: any }, picked: { any }): ({ any }, { any })
	local want, release, lease = {}, {}, {}
	for _, thing in picked do
		want[thing] = true
		if not lit[thing] then
			table.insert(lease, thing)
		end
	end
	for thing in lit do
		if not want[thing] then
			table.insert(release, thing)
		end
	end
	return release, lease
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
