--!strict
-- Pure collector rules: the belt of characters for sale, base slots and passive income.
-- Placed characters are the inventory's equipped items (Inventory slots = base slots).

local Rules = {}

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	-- found: every character id ever owned (the index); it survives rebirths and trades.
	-- lastSeen: os.time() of the last server tick for this save (0 for a new one).
	-- daily: the last claimed streak day (-1 = never) and count.
	return {
		currencies = currencies,
		inventory = {},
		nextUid = 0,
		found = {},
		rebirths = 0,
		lastSeen = 0,
		daily = { day = -1, streak = 0 },
	}
end

-- Save migrations: v2 added the index (seeded from what the save owns) and the rebirth count.
Rules.migrations = {
	[1] = function(data: any): any
		data.found, data.rebirths = {}, data.rebirths or 0
		Rules.discover(data)
		return data
	end,
	-- v3 added lastSeen for offline earnings; an old save starts its clock on its next join.
	[2] = function(data: any): any
		data.lastSeen = 0
		return data
	end,
	-- v4 holds the daily streak live ops pays (LiveOps.defaults): never claimed.
	[3] = function(data: any): any
		data.daily = data.daily or { day = -1, streak = 0 }
		return data
	end,
}

-- Offline earnings on join: `idle.rate` of what the placed characters earn at `bonus`, for
-- the time away up to `idle.maxOfflineSeconds`. A new save or a clock gone back pays nothing.
function Rules.offline(config: any, collection: any, data: any, now: number, bonus: number): number
	local since = if data.lastSeen > 0 then data.lastSeen else now
	local away = math.clamp(now - since, 0, config.idle.maxOfflineSeconds)
	data.lastSeen = now
	return math.floor(Rules.income(collection, data, {}, bonus) * away * config.idle.rate)
end

-- Base slots for a player: the config's slots plus every owned pass's `slots` perk.
function Rules.slots(config: any, owns: (passId: number) -> boolean): number
	local slots = config.base.slots
	for _, pass in config.monetization.passes do
		if pass.perk.slots and owns(pass.id) then
			slots += pass.perk.slots
		end
	end
	return slots
end

-- Summed `bonus` perk of owned passes (Double Cash adds 1).
function Rules.passBonus(config: any, owns: (passId: number) -> boolean): number
	local bonus = 0
	for _, pass in config.monetization.passes do
		if pass.perk.bonus and owns(pass.id) then
			bonus += pass.perk.bonus
		end
	end
	return bonus
end

-- Income bonus: owned passes' `bonus` perks, +bonusPerRebirth for every rebirth and a live
-- event's `boost` (Rules.eventBoost).
function Rules.bonus(
	config: any,
	data: any,
	owns: (passId: number) -> boolean,
	boost: number?
): number
	local rebirths = config.rebirth.bonusPerRebirth * (data.rebirths or 0)
	return Rules.passBonus(config, owns) + rebirths + (boost or 0)
end

-- The daily login streak (framework DailyStreak), paid in Cash.
function Rules.daily(config: any): any
	return { currency = config.cash, rewards = config.returns.daily }
end

-- The weekend boost at `now` (0 on weekdays), from framework LiveEvents' weekend preset.
function Rules.eventBoost(config: any, liveEvents: any, now: number): number
	local weekend = liveEvents.weekends(now - 2 * 86400, 1, config.returns.weekend)
	return #liveEvents.active(weekend, now) * config.returns.weekend
end

-- The HUD's return hooks: the streak day with tomorrow's reward, and the weekend boost if on.
function Rules.returns(config: any, data: any, boost: number): (string, string)
	local streak = if data.daily then data.daily.streak else 0
	local rewards = config.returns.daily
	local tomorrow = rewards[streak % #rewards + 1]
	local event = if boost > 0 then `Weekend: +{boost * 100}% {config.cash}` else ""
	return `Streak day {streak}: {tomorrow} {config.cash} tomorrow`, event
end

-- Rebirth intent: refused while `busy` (a trade is open or a steal involves the player's
-- characters), since those hold uids. `perform` pays (Rebirth.perform), then every
-- character is given up.
function Rules.rebirth(data: any, busy: boolean, perform: () -> boolean): boolean
	if busy or not perform() then
		return false
	end
	data.inventory = {}
	return true
end

-- Cash per second from placed characters, skipping uids being carried off by a thief.
function Rules.income(
	collection: any,
	data: any,
	carried: { [string]: boolean },
	bonus: number
): number
	local total = 0
	for uid, item in data.inventory or {} do
		if item.equipped and not carried[uid] then
			total += collection.byId[item.id].income or 0
		end
	end
	return math.floor(total * (1 + bonus))
end

-- Adds every owned character to the index; returns how many ids it now holds.
function Rules.discover(data: any): number
	local found = 0
	for _, item in data.inventory do
		data.found[item.id] = true
	end
	for _ in data.found do
		found += 1
	end
	return found
end

-- The player-list leaderboard (#295 social pull): Cash, rebirths and index size, in order.
function Rules.leaderstats(config: any, data: any): { { name: string, value: number } }
	local found = 0
	for _ in data.found do
		found += 1
	end
	return {
		{ name = config.cash, value = data.currencies[config.cash] or 0 },
		{ name = "Rebirths", value = data.rebirths or 0 },
		{ name = "Index", value = found },
	}
end

-- The HUD's goals (#295): `next`, the cheapest character that beats the weakest placed one
-- (any, while a slot is free), and the rebirth, each with its cost and seconds at `income`
-- (0 once affordable, nil with no income); plus index progress and `unlock`, the character
-- the fewest rebirths away (a spec `rebirths` gate; the belt shows it, Rules.buy refuses it).
function Rules.goals(config: any, collection: any, data: any, income: number, slots: number): any
	local cash, placed, weakest = data.currencies[config.cash] or 0, 0, math.huge
	for _, item in data.inventory do
		if item.equipped then
			placed += 1
			weakest = math.min(weakest, collection.byId[item.id].income or 0)
		end
	end
	weakest = if placed < slots then -1 else weakest
	local function eta(cost: number): any
		local seconds = if cost <= cash then 0 elseif income > 0 then (cost - cash) / income else nil
		return { cost = cost, seconds = seconds and math.ceil(seconds) }
	end
	local best, unlock
	local rebirths = data.rebirths or 0
	for _, character in config.collection.collectibles do
		local needs = character.rebirths or 0
		if needs > rebirths then
			unlock = if unlock and unlock.rebirths <= needs then unlock else character
		elseif character.income > weakest and (not best or character.value < best.value) then
			best = character
		end
	end
	local goals = {
		rebirth = eta(
			math.floor(config.rebirth.baseCost * config.rebirth.growth ^ (data.rebirths or 0))
		),
	}
	goals.found, goals.total = Rules.discover(data), #config.collection.collectibles
	goals.cash = cash
	if unlock then -- the longer goal: the next rebirth-gated character
		goals.unlock = { name = unlock.name, rebirths = unlock.rebirths }
	end
	if best then
		goals.next = eta(best.value)
		goals.next.name = best.name
	end
	return goals
end

-- Roll sources and their odds tables, for the paid-random-items gate (tests/OddsGate.spec).
-- The belt rolls for free and shows each character before anyone pays, so it is not paid.
function Rules.rollSources(config: any): { any }
	return { { name = "Belt", rarities = config.collection.rarities, paid = false } }
end

-- Shared server belt: drops expired offers, then adds `id` unless the belt is full.
function Rules.addOffer(config: any, belt: any, id: string, now: number)
	for uid, offer in belt.offers do
		if offer.expires <= now then
			belt.offers[uid] = nil
		end
	end
	local count = 0
	for _ in belt.offers do
		count += 1
	end
	if count < config.belt.size then
		belt.next += 1
		belt.offers[`o{belt.next}`] = { id = id, expires = now + config.belt.lifetime }
	end
end

-- Game feel: tapping a belt goofball you can't afford yet makes it blow a raspberry and roll on
-- (the comedy block's funny fail). Nothing is spent, and it plays at most once every
-- FUMBLE_SECONDS per player so mashing doesn't spam. Full storage is a goal, not a joke.
Rules.FUMBLE_SECONDS = 3
function Rules.fumbles(reason: string?, last: number?, now: number): boolean
	local broke = reason ~= nil and string.find(reason, "^not enough") ~= nil
	return broke and (last == nil or now - last >= Rules.FUMBLE_SECONDS)
end

-- Buys a belt offer: the first buyer who can afford it and has room gets it, exactly once.
function Rules.buy(
	config: any,
	economy: any,
	inventory: any,
	owner: any,
	data: any,
	belt: any,
	offerUid: string,
	now: number
): (string?, string?)
	local offer = belt.offers[offerUid]
	if not offer or offer.expires <= now then
		return nil, "offer gone"
	end
	local character = inventory.collection.byId[offer.id]
	if (character.rebirths or 0) > (data.rebirths or 0) then
		return nil, "needs more rebirths"
	end
	if inventory:count(data) >= inventory.capacity then
		return nil, "storage full"
	end
	local price = character.value
	local ok, reason =
		economy:apply(owner, data, { currency = config.cash, amount = -price, reason = "Shop" })
	if not ok then
		return nil, reason
	end
	belt.offers[offerUid] = nil
	return inventory:add(data, offer.id)
end

-- Centre (x, z) of a plot's base: bases sit in a row, 70 studs apart.
function Rules.baseCenter(plot: number): (number, number)
	return (plot - 1) * 70, 60
end

-- Lowest plot number not in `plotOf` (player -> plot), so bases fill gaps left by leavers.
function Rules.freePlot(plotOf: { [any]: number }): number
	local taken = {}
	for _, plot in plotOf do
		taken[plot] = true
	end
	local plot = 1
	while taken[plot] do
		plot += 1
	end
	return plot
end

-- What every client sees of one base: placed characters by uid, carried uids, lock state.
function Rules.baseView(
	data: any,
	plot: number,
	carried: { [string]: boolean },
	locked: boolean
): any
	local placed = {}
	for uid, item in data.inventory do
		if item.equipped then
			placed[uid] = item.id
		end
	end
	return { plot = plot, placed = placed, carried = carried, locked = locked }
end

-- Who may visit this player's base: their own choice, else the spec's social.visits, else friends.
function Rules.visitSetting(config: any, data: any): string
	return data.visits or (config.social and config.social.visits) or "friends"
end

return Rules
