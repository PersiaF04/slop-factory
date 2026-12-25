--!strict
-- Between-match progression: owned units and their levels (data.units[id] = level), summons,
-- level-ups and the loadout. Server-only writes; the client reads it for display.

local Meta = {}

function Meta.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	local starter = config.loadout.starter
	-- dry: summons in a row below the pity rarity (old saves get 0 from reconcile).
	return {
		currencies = currencies,
		units = { [starter] = 1 },
		loadout = { starter },
		dry = 0,
		seenAt = 0,
		ascended = {}, -- unit id -> times ascended
		daily = { day = -1, streak = 0 }, -- LiveOps streak, never claimed on a fresh save
	}
end

-- Save migrations: v2 added the summon pity meter, empty for an existing save.
Meta.migrations = {
	[1] = function(data: any): any
		data.dry = data.dry or 0
		return data
	end,
	[2] = function(data: any): any -- v3: last seen unknown, so no overnight cache yet
		data.seenAt = data.seenAt or 0
		return data
	end,
	[3] = function(data: any): any -- v4: no unit ascended yet
		data.ascended = data.ascended or {}
		return data
	end,
}

-- Summon roll sources, for the paid random items gate (#93). Summons are paid when a
-- product grants the summon currency.
function Meta.rollSources(config: any): { any }
	local paid = false
	for _, product in config.monetization.products do
		paid = paid or product.grant.currency == config.summon.currency
	end
	return { { name = "Summon", rarities = config.collection.rarities, paid = paid } }
end

local function rank(config: any, rarity: string): number
	for index, entry in config.collection.rarities do
		if entry.name == rarity then
			return index
		end
	end
	return 0
end

-- The pity summon's pool as a Collectibles spec (the pity rarity and every rarer one), or
-- nil when the spec has no pity.
function Meta.pitySpec(config: any): any
	local pity = config.summon.pity
	if not pity then
		return nil
	end
	local floor, rarities, units = rank(config, pity.rarity), {}, {}
	for index, rarity in config.collection.rarities do
		if index >= floor then
			table.insert(rarities, rarity)
		end
	end
	for _, unit in config.collection.collectibles do
		if rank(config, unit.rarity) >= floor then
			table.insert(units, unit)
		end
	end
	return { rarities = rarities, collectibles = units }
end

-- One summon roll: the roll that would make `dry` reach pity.after draws from the pity pool.
-- Returns the unit and the new dry count; the server stores it only once the spend succeeds.
-- `draw(pool)` rolls with server RNG (Odds.roll); `pools` = { all, pity } Collections.
function Meta.pityRoll(
	config: any,
	pools: any,
	dry: number,
	draw: (pool: any) -> any
): (any, number)
	local pity = config.summon.pity
	local pool = if pity and dry + 1 >= pity.after then pools.pity else pools.all
	local unit = draw(pool)
	if not pity or rank(config, unit.rarity) >= rank(config, pity.rarity) then
		return unit, 0
	end
	return unit, dry + 1
end

-- The pity meter under the published odds, so bad luck still shows progress; nil without pity.
function Meta.pityText(config: any, dry: number): string?
	local pity = config.summon.pity
	return pity and `Pity {dry}/{pity.after}: {pity.rarity} or better by summon {pity.after}`
end

-- Gives a unit: a new one starts at level 1, a duplicate adds a level up to the max.
function Meta.give(config: any, data: any, unitId: string)
	data.units[unitId] = math.min((data.units[unitId] or 0) + 1, config.levels.max)
end

-- One summon: spends `cost` (the summon's, or a direct-buy price) and gives `unitId`, which
-- the server picked (an Odds roll, or the restricted player's choice; see RandomPolicy).
function Meta.summon(
	config: any,
	economy: any,
	owner: any,
	data: any,
	unitId: string,
	cost: number?
): (boolean, string?)
	local delta = {
		currency = config.summon.currency,
		amount = -(cost or config.summon.cost),
		reason = "Shop",
	}
	local ok, reason = economy:apply(owner, data, delta)
	if ok then
		Meta.give(config, data, unitId)
	end
	return ok, reason
end

-- Coins to raise a unit from `level` to the next.
function Meta.levelCost(config: any, level: number): number
	return math.floor(config.levels.cost * config.levels.growth ^ (level - 1))
end

function Meta.levelUp(
	config: any,
	economy: any,
	owner: any,
	data: any,
	unitId: string
): (boolean, string?)
	local level = data.units[unitId]
	if not level or level >= config.levels.max then
		return false, "can't level up"
	end
	local delta = {
		currency = config.levels.currency,
		amount = -Meta.levelCost(config, level),
		reason = "Shop",
	}
	local ok, reason = economy:apply(owner, data, delta)
	if ok then
		data.units[unitId] = level + 1
	end
	return ok, reason
end

-- A unit's damage bonus from its level, for Sim.step.
function Meta.damageBonus(config: any, data: any, unitId: string): number
	local ascended = (data.ascended and data.ascended[unitId] or 0) * (config.levels.ascend or 0)
	return ((data.units[unitId] or 1) - 1) * config.levels.bonus + ascended
end

-- The price of an ascension: the same as the unit's last level-up.
function Meta.ascendCost(config: any): number
	return Meta.levelCost(config, config.levels.max - 1)
end

-- Ascends a max-level unit (the prestige sink): it goes back to level 1 for Meta.ascendCost,
-- and each ascension adds levels.ascend to match Coins and its damage, for good.
function Meta.ascend(config: any, economy: any, owner: any, data: any, unitId: string): boolean
	local level = data.units[unitId]
	if not config.levels.ascend or level ~= config.levels.max then
		return false
	end
	local delta =
		{ currency = config.levels.currency, amount = -Meta.ascendCost(config), reason = "Shop" }
	if not economy:apply(owner, data, delta) then
		return false
	end
	data.units[unitId] = 1
	data.ascended[unitId] = (data.ascended[unitId] or 0) + 1
	return true
end

-- The match Coins multiplier from every ascension the player has made.
function Meta.coinBonus(config: any, data: any): number
	local total = 0
	for _, times in data.ascended or {} do
		total += times
	end
	return 1 + total * (config.levels.ascend or 0)
end

-- Loadout slots and match speed from owned passes (`owns(passId)`).
function Meta.loadoutSlots(config: any, owns: (passId: number) -> boolean): number
	local slots = config.loadout.slots
	for _, pass in config.monetization.passes do
		slots += if pass.perk.loadoutSlots and owns(pass.id) then pass.perk.loadoutSlots else 0
	end
	return slots
end
function Meta.matchSpeed(config: any, owns: (passId: number) -> boolean): number
	local speed = 1
	for _, pass in config.monetization.passes do
		speed = if pass.perk.matchSpeed and owns(pass.id)
			then math.max(speed, pass.perk.matchSpeed)
			else speed
	end
	return speed
end

-- Sets the loadout: 1 to `slots` different units the player owns.
function Meta.setLoadout(data: any, ids: { string }, slots: number): boolean
	if #ids < 1 or #ids > slots then
		return false
	end
	for i, id in ids do
		if type(id) ~= "string" or not data.units[id] or table.find(ids, id) ~= i then
			return false
		end
	end
	data.loadout = table.clone(ids)
	return true
end

-- Coins for a finished match: each cleared wave, `killShare` of the kill bounty (so every
-- kill counts, won or lost), plus a bonus for winning.
function Meta.reward(config: any, match: any): number
	local cleared = if match.result == "won" then match.wave else math.max(match.wave - 1, 0)
	local kills = math.floor((match.bounty or 0) * (config.rewards.killShare or 0))
	return cleared * config.rewards.perWave
		+ kills
		+ (if match.result == "won" then config.rewards.win else 0)
end

-- Summon currency for a finished match: only a win pays, scaled by the difficulty's reward,
-- so summons (the collection) can be earned by playing, not only bought.
function Meta.summonReward(config: any, match: any): number
	if match.result ~= "won" then
		return 0
	end
	for _, difficulty in config.difficulties do -- not Rules.byId: Rules requires Meta
		if difficulty.id == match.difficulty then
			return math.floor((config.rewards.summonWin or 0) * difficulty.reward)
		end
	end
	return 0
end

-- The daily login streak (framework DailyStreak), paid in the match reward currency; specs
-- without `returns` get Meta.DAILY.
Meta.DAILY = { 50, 75, 100, 150, 200, 250, 500 }
function Meta.daily(config: any): any
	local returns = config.returns
	return { currency = config.rewards.currency, rewards = returns and returns.daily or Meta.DAILY }
end

-- The weekend event's match Coins boost at `now` (0 on weekdays or without `returns.weekend`),
-- from framework LiveEvents' weekend preset (passed in: Meta stays free of framework paths).
function Meta.eventBoost(config: any, liveEvents: any, now: number): number
	local boost = config.returns and config.returns.weekend or 0
	if boost <= 0 then
		return 0
	end
	return #liveEvents.active(liveEvents.weekends(now - 2 * 86400, 1, boost), now) * boost
end

-- The overnight supply cache: Coins for the hours since `seenAt` (unix seconds; 0 = never),
-- capped at capHours, so a day away pays the same as a night. 0 without `returns.offline`.
function Meta.offline(config: any, seenAt: number, now: number): number
	local offline = config.returns and config.returns.offline
	if not offline or seenAt <= 0 or now <= seenAt then
		return 0
	end
	return math.floor(math.min((now - seenAt) / 3600, offline.capHours) * offline.perHour)
end

-- Remote check for SetLoadout: a list of at most `max` id strings.
function Meta.idList(max: number): (value: any) -> boolean
	return function(value)
		if type(value) ~= "table" or #value > max then
			return false
		end
		local count = 0
		for key, id in value do
			count += 1
			if type(key) ~= "number" or type(id) ~= "string" or #id > 32 then
				return false
			end
		end
		return count == #value
	end
end

return Meta
