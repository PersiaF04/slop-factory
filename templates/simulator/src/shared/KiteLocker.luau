--!strict
-- Kite Locker (#1191): every kite a player can fly, owned or locked, as the locker's grid shows
-- it. Tier kites come with Bigger Kite levels bought in the Shop (the level's own kite flies;
-- earlier ones are outgrown); event kites are bought with an event's currency and kept after
-- it. Pure rules over the replicated Upgrade, EventKites and EventKite attributes. Equipping
-- only ever asks the server (EquipEventKite), which checks ownership again.

local KiteLocker = {}

KiteLocker.TEXT = {
	title = "Kite Locker",
	open = "My Kites",
	equip = "Fly It",
	flying = "Flying",
	outgrown = "Outgrown",
	locked = "Locked",
	owned = "%d / %d kites",
	shop = "Shop: %s level %d",
	event = "Event: %s",
	cost = "%s %s",
	bonus = "x%s earnings",
	abilities = "Abilities: %s",
}

export type Entry = {
	key: string, -- unique across kinds ("tier:3", "event:frisbee")
	id: string?, -- the event kite id EquipEventKite takes; nil for a tier kite
	index: number?, -- a tier kite's index in TIERS
	name: string,
	perk: string,
	bonus: number?, -- an event kite's multiplier (1.5)
	mesh: string?, -- a tier's KiteMeshes model
	owned: boolean,
	flying: boolean,
	outgrown: boolean?, -- an owned tier kite below the player's level kite
	source: string, -- "shop" (a tier kite) | "event"
	sourceText: string, -- where a locked kite comes from
}

export type State = { level: number, owned: { string }, flying: string? }

-- The tier kite the level flies: the last tier whose `at` the level has reached (1 below all).
function KiteLocker.tierIndex(tiers: { any }, level: number): number
	local index = 1
	for i, tier in tiers do
		if level >= tier.at then
			index = i
		end
	end
	return index
end

-- Every kite in locker order: owned ones first, the flown one leading, each group in spec
-- order. `tiers` is the game's KiteTiers.TIERS (empty for a game without tier kites).
function KiteLocker.entries(config: any, tiers: { any }, state: State): { Entry }
	local T, list, events = KiteLocker.TEXT, {} :: { Entry }, table.clone(config.events or {})
	local level, upgrade = KiteLocker.tierIndex(tiers, state.level), config.upgrade or {}
	if config.event then
		table.insert(events, 1, config.event)
	end
	local eventFlying = false -- only an owned kite the spec still lists can fly
	for i, tier in tiers do
		table.insert(list, {
			key = `tier:{i}`,
			index = i,
			name = tier.name,
			perk = tier.perk or "",
			mesh = tier.mesh,
			owned = i <= level,
			flying = i == level,
			outgrown = i < level,
			source = "shop",
			sourceText = string.format(T.shop, upgrade.name or "", tier.at),
		})
	end
	for _, event in events do
		local from = string.format(T.event, event.name)
		for _, kite in event.kites or {} do
			local owned = table.find(state.owned, kite.id) ~= nil
			eventFlying = eventFlying or (owned and state.flying == kite.id)
			table.insert(list, {
				key = `event:{kite.id}`,
				id = kite.id,
				name = kite.name,
				perk = kite.perk or "",
				bonus = kite.bonus,
				owned = owned,
				flying = owned and state.flying == kite.id,
				source = "event",
				sourceText = `{from}  {string.format(
					T.cost,
					tostring(kite.cost),
					event.currency or ""
				)}`,
			})
		end
	end
	if eventFlying and list[level] then
		list[level].flying = false -- the event kite flies instead of the level's
	end
	local order = {}
	for i, e in list do
		order[e.key] = i + (if e.flying then -1e6 elseif e.owned then 0 else 1e6)
	end
	table.sort(list, function(a, b)
		return order[a.key] < order[b.key]
	end)
	return list
end

-- What Equip sends for an entry: (true, id) fires EquipEventKite(id), where a nil id goes back to
-- the level's tier kite; false when the kite is locked, outgrown or already flying.
function KiteLocker.intent(entry: Entry): (boolean, string?)
	if not entry.owned or entry.flying or entry.outgrown then
		return false, nil
	end
	return true, entry.id
end

return KiteLocker
