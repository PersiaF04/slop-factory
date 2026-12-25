--!strict
-- Pure simulator rules shared by server and client (the client only uses them for display).

local Rules = {}

-- Breeze earned by one training click.
function Rules.trainGain(config: any, zoneId: string, multiplier: number): number
	local zone = Rules.zone(config, zoneId)
	return math.floor(config.train.base * (1 + (zone and zone.bonus or 0)) * multiplier)
end

function Rules.zone(config: any, zoneId: string): any
	for _, zone in config.zones do
		if zone.id == zoneId then
			return zone
		end
	end
	return nil
end

-- Free zones are always open; paid zones once bought (data.zones[id] = true).
function Rules.isUnlocked(config: any, data: any, zoneId: string): boolean
	local zone = Rules.zone(config, zoneId)
	return zone ~= nil and (zone.cost == 0 or (data.zones ~= nil and data.zones[zoneId] == true))
end

-- Buys a paid zone with the config's train currency through the economy ledger.
function Rules.unlockZone(
	config: any,
	economy: any,
	owner: any,
	data: any,
	zoneId: string
): (boolean, string?)
	local zone = Rules.zone(config, zoneId)
	if not zone or Rules.isUnlocked(config, data, zoneId) then
		return false, "nothing to unlock"
	end
	local delta = { currency = config.train.currency, amount = -zone.cost, reason = "Shop" }
	local ok, reason = economy:apply(owner, data, delta)
	if ok then
		data.zones = data.zones or {}
		data.zones[zoneId] = true
	end
	return ok, reason
end

-- Buys one egg: checks for inventory room first, then spends the price (`cost`, the egg's by
-- default), then adds the pet picked by `roll` (server RNG). Returns the new item's uid.
function Rules.hatch(
	config: any,
	economy: any,
	inventory: any,
	owner: any,
	data: any,
	roll: () -> string,
	cost: number?
): (string?, string?)
	if inventory:count(data) >= inventory.capacity then
		return nil, "inventory full"
	end
	local amount = -(cost or config.egg.cost)
	local price = { currency = config.egg.currency, amount = amount, reason = "Shop" }
	local ok, reason = economy:apply(owner, data, price)
	if not ok then
		return nil, reason
	end
	return inventory:add(data, roll())
end

-- Summed bonus of the passes the player owns (`owns(passId)`), for the "pass" source.
function Rules.passBonus(config: any, owns: (passId: number) -> boolean): number
	local bonus = 0
	for _, pass in config.monetization.passes do
		if pass.perk.bonus and owns(pass.id) then
			bonus += pass.perk.bonus
		end
	end
	return bonus
end

-- Egg luck (see framework Odds): 1 plus every owned pass's `luck` perk.
function Rules.luck(config: any, owns: (passId: number) -> boolean): number
	local luck = 1
	for _, pass in config.monetization.passes do
		if pass.perk.luck and owns(pass.id) then
			luck += pass.perk.luck
		end
	end
	return luck
end

-- An egg is a paid random item when its currency can be bought with Robux (a product grants it).
function Rules.isPaid(config: any, currency: string): boolean
	for _, product in config.monetization.products do
		if product.grant.currency == currency then
			return true
		end
	end
	return false
end

-- Roll sources and their odds tables, for the paid-random-items gate (tests/OddsGate.spec).
function Rules.rollSources(config: any): { any }
	local paid = Rules.isPaid(config, config.egg.currency)
	return { { name = config.egg.name, rarities = config.collection.rarities, paid = paid } }
end

-- Multipliers stack for this player: rebirths, equipped pets and an optional pass bonus.
function Rules.stack(
	config: any,
	data: any,
	petBonuses: { number },
	passBonus: number
): { [string]: { number } }
	return {
		rebirth = { config.rebirth.bonusPerRebirth * (data.rebirths or 0) },
		pet = petBonuses,
		pass = { passBonus },
	}
end

-- Short number for small screens: 999, 1.2K, 3.4M, 5.6B, 7.8T.
function Rules.abbreviate(n: number): string
	local units = {
		{ size = 1e12, suffix = "T" },
		{ size = 1e9, suffix = "B" },
		{ size = 1e6, suffix = "M" },
		{ size = 1e3, suffix = "K" },
	}
	for _, unit in units do
		if math.abs(n) >= unit.size then
			return string.format("%.1f%s", math.floor(n / unit.size * 10) / 10, unit.suffix)
		end
	end
	return tostring(math.floor(n))
end

-- Leaderboard rows for the HUD: the top `entries` ({ rank, name, score }), then the viewer's
-- own row with how many more rebirths pass the next rank above them, a "just one more" goal.
function Rules.boardRows(entries: { any }, userId: number, score: number): { string }
	local rows, listed, above = {}, false, nil
	for _, entry in entries do
		listed = listed or entry.userId == userId
		above = if entry.score > score then entry else above
		table.insert(rows, `#{entry.rank} {entry.name} {Rules.abbreviate(entry.score)}`)
	end
	local you = `You {Rules.abbreviate(score)}`
	if listed then
		return rows
	elseif above then
		table.insert(rows, `{you}  +{above.score - score + 1} to #{above.rank}`)
	else
		table.insert(rows, `{you}  #1`)
	end
	return rows
end

-- Pet trades: at most `size` pets a side; the richer side is worth at most maxValueRatio x.
Rules.TRADE = { size = 3, maxValueRatio = 4 }

-- Pets from a paid egg trade only when both players may trade paid items (#93).
function Rules.canTrade(
	eggIsPaid: boolean,
	allowed: (player: any) -> boolean,
	a: any,
	b: any
): boolean
	return not eggIsPaid or (allowed(a) and allowed(b))
end

-- The offer after tapping `uid`: toggles it in or out of `current`.
function Rules.toggleOffer(current: { string }, uid: string): { string }
	local offer = table.clone(current)
	local index = table.find(offer, uid)
	if index then
		table.remove(offer, index)
	else
		table.insert(offer, uid)
	end
	return offer
end

-- Who Trade asks: the closest of `others` ({ player, position }) within `range` studs.
function Rules.nearest(origin: Vector3, others: { any }, range: number): any
	local best, bestDistance = nil, range
	for _, other in others do
		local distance = (other.position - origin).Magnitude
		if distance <= bestDistance then
			best, bestDistance = other.player, distance
		end
	end
	return best
end

function Rules.petName(config: any, id: string): string
	for _, pet in config.collection.collectibles do
		if pet.id == id then
			return pet.name
		end
	end
	return id
end

-- One side's view of an open trade: its own offered uids, the other side's pet names, and
-- the confirmations as { mine, theirs }. Built on the server; the client only shows it.
function Rules.tradeView(config: any, trade: any, player: any, other: any, otherData: any): any
	local theirs = {}
	for _, uid in trade.offers[other] do
		local item = otherData and otherData.inventory[uid]
		table.insert(theirs, if item then Rules.petName(config, item.id) else "?")
	end
	local confirmed = { trade.confirmed[player] == true, trade.confirmed[other] == true }
	return { mine = trade.offers[player], theirs = theirs, confirmed = confirmed }
end

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return { currencies = currencies, zones = {}, rebirths = 0, inventory = {}, nextUid = 0 }
end

return Rules
