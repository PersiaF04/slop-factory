--!strict
-- Heroic Critter Egg (#981): the event egg's weighted roll, its pity and its relative power.
-- The spec (`event.egg`) lists critters commonest first; `odds` are percentages summing to 100.
-- Pure: the server injects the RNG (`random()` in [0, 1)) and keeps the pity counter in the save.

local EventEgg = {}

-- The event egg's spec, or nil when the game has no event (or the event no egg).
function EventEgg.spec(config: any): any?
	return config.event and config.event.egg
end

-- A critter's place in the list (1 = commonest), 0 for an unknown id.
local function rank(egg: any, id: string): number
	for index, critter in egg.critters do
		if critter.id == id then
			return index
		end
	end
	return 0
end

-- Weighted pick among the critters from index `from` on.
local function pick(critters: { any }, from: number, random: () -> number): any
	local total = 0
	for index = from, #critters do
		total += critters[index].odds
	end
	local roll = random() * total
	for index = from, #critters do
		roll -= critters[index].odds
		if roll < 0 then
			return critters[index]
		end
	end
	return critters[#critters]
end

-- One roll at the listed odds, no pity.
function EventEgg.roll(egg: any, random: () -> number): any
	return pick(egg.critters, 1, random)
end

-- One hatch with pity: `pity` counts hatches since the last `pity.atLeast` or rarer, and the
-- `pity.every`-th such hatch rolls only among that rarity and rarer (at their listed odds).
-- Returns the critter and the new counter.
function EventEgg.hatch(egg: any, pity: number, random: () -> number): (any, number)
	local rule = egg.pity
	if not rule then
		return pick(egg.critters, 1, random), 0
	end
	local floor = rank(egg, rule.atLeast)
	local due = pity + 1 >= rule.every
	local critter = pick(egg.critters, if due then floor else 1, random)
	return critter, if rank(egg, critter.id) >= floor then 0 else pity + 1
end

-- Hatches until the pity hatch (1 = the next one is guaranteed), for the odds panel.
function EventEgg.pityLeft(egg: any, pity: number): number
	return if egg.pity then math.max(1, egg.pity.every - pity) else 0
end

-- The player's best owned critter power: an event critter's stored `power`, else the pet's
-- `bonus`. With no pets yet it is the first pet's bonus, so a first event hatch still counts.
function EventEgg.best(config: any, data: any): number
	local bonus, best = {}, 0
	for _, pet in config.collection.collectibles do
		bonus[pet.id] = pet.bonus or 0
	end
	for _, item in data.inventory or {} do
		best = math.max(best, item.power or bonus[item.id] or 0)
	end
	local first = config.collection.collectibles[1]
	return if best > 0 then best else (first and first.bonus or 0)
end

-- An event critter's power: its multiplier times the best owned power at hatch time.
function EventEgg.power(critter: any, best: number): number
	return critter.power * best
end

-- Every event's critters (#1017): this event's egg first, then the spec's other `events`, so a
-- critter hatched in any event stays a known pet everywhere after it. Also each critter id's
-- egg currency, for the paid flag.
local function allCritters(config: any): ({ any }, { [string]: string })
	local list, currency = {}, {}
	local events = { config.event }
	for _, event in config.events or {} do
		if event ~= config.event then
			table.insert(events, event)
		end
	end
	for _, event in events do
		for _, critter in event.egg and event.egg.critters or {} do
			table.insert(list, critter)
			currency[critter.id] = event.currency
		end
	end
	return list, currency
end

-- Event critters as collectibles (for Collectibles.new and Rules.pet): the rarity is the spec
-- rarity whose weight is nearest the critter's odds (log scale); the value is the top pet's, so
-- a full inventory lets ordinary pets go first; bonus 0, since each item stores its own power.
-- `paid(currency)` (Rules.isPaid) marks critters whose egg costs a Robux-sold currency `paid`,
-- so Trades lets them change hands only where PolicyService allows paid item trading (#1566).
function EventEgg.collectibles(config: any, paid: ((currency: string) -> boolean)?): { any }
	local list, top = {}, 0
	for _, pet in config.collection.collectibles do
		top = math.max(top, pet.value)
	end
	local critters, currency = allCritters(config)
	for _, critter in critters do
		local rarity, gap = nil, math.huge
		for _, tier in config.collection.rarities do
			local off = math.abs(math.log(tier.weight / critter.odds))
			if off < gap then
				rarity, gap = tier.name, off
			end
		end
		table.insert(list, {
			id = critter.id,
			name = critter.name,
			rarity = rarity,
			value = top,
			bonus = 0,
			event = true,
			paid = if paid and currency[critter.id] then paid(currency[critter.id]) else nil,
		})
	end
	return list
end

-- The inventory's collection: the spec's pets plus the event critters.
function EventEgg.collection(config: any, paid: ((currency: string) -> boolean)?): any
	local items = table.clone(config.collection.collectibles)
	for _, critter in EventEgg.collectibles(config, paid) do
		table.insert(items, critter)
	end
	return { rarities = config.collection.rarities, collectibles = items }
end

return EventEgg
