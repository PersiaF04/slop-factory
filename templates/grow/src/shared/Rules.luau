--!strict
-- Pure grow rules: planting, real-time growth, mutation rolls, harvest and sell.
-- data.seeds[id] counts owned seeds; data.beds[tostring(i)] is { seed, plantedAt, growSeconds } or nil;
-- data.crops lists harvested { seed, mutation? } waiting to be sold. Times are server
-- os.time() seconds, saved with the plot, so growth continues while the owner is offline.

local Rules = {}

function Rules.seed(config: any, id: string): any
	for _, seed in config.seeds do
		if seed.id == id then
			return seed
		end
	end
	return nil
end

-- Planting spots: the plot's own plus any pass bonus.
function Rules.slots(config: any, data: any, bonus: number?): number
	return config.slots + (data.extraSlots or 0) + (bonus or 0)
end

-- Plants one owned seed in an empty bed. `growth` scales the timer (0.5 = twice as fast)
-- and is fixed at planting time.
function Rules.plant(
	config: any,
	data: any,
	bed: number,
	id: string,
	now: number,
	growth: number?,
	bonus: number?
): (boolean, string?)
	local seed = Rules.seed(config, id)
	if not seed then
		return false, "unknown seed"
	end
	if bed < 1 or bed > Rules.slots(config, data, bonus) or bed % 1 ~= 0 then
		return false, "no such bed"
	end
	if data.beds[tostring(bed)] then
		return false, "bed in use"
	end
	if (data.seeds[id] or 0) < 1 then
		return false, "no seed"
	end
	data.seeds[id] -= 1
	local seconds = math.max(1, math.ceil(seed.growSeconds * (growth or 1)))
	data.beds[tostring(bed)] = { seed = id, plantedAt = now, growSeconds = seconds }
	return true, nil
end

-- Growth from 0 to 1. A clock that went backwards counts as no progress.
function Rules.progress(planting: any, now: number): number
	return math.clamp((now - planting.plantedAt) / planting.growSeconds, 0, 1)
end

-- Rolls one mutation id (or nil) from `random()` in [0, 1); `boost` multiplies every chance.
function Rules.mutation(config: any, random: () -> number, boost: number?): string?
	local roll, edge = random(), 0
	for _, mutation in config.mutations do
		edge += mutation.chance * (boost or 1)
		if roll < edge then
			return mutation.id
		end
	end
	return nil
end

-- Harvests a fully grown bed into data.crops; returns the crop.
function Rules.harvest(
	config: any,
	data: any,
	bed: number,
	now: number,
	random: () -> number,
	boost: number?
): any
	local planting = data.beds[tostring(bed)]
	if not planting or Rules.progress(planting, now) < 1 then
		return nil
	end
	data.beds[tostring(bed)] = nil
	local mutation = Rules.mutation(config, random, boost)
	-- Pity: after `mutationPity - 1` plain harvests in a row the next one is the commonest
	-- mutation, so bad luck still builds toward a find (data.dry is the meter the HUD shows).
	if not mutation and config.mutationPity and (data.dry or 0) + 1 >= config.mutationPity then
		local commonest = config.mutations[1]
		for _, entry in config.mutations do
			commonest = if entry.chance > commonest.chance then entry else commonest
		end
		mutation = commonest.id
	end
	data.dry = if mutation then 0 else (data.dry or 0) + 1
	local crop = { seed = planting.seed, mutation = mutation }
	table.insert(data.crops, crop)
	data.index[Rules.variant(crop.seed, crop.mutation)] = true
	return crop
end

-- Crop index (data.index[key] = true once harvested): every seed plain plus each mutation.
function Rules.variant(seed: string, mutation: string?): string
	return `{seed}/{mutation or "Plain"}`
end

-- One seed's variants as { key, mutation? }, plain first.
function Rules.variants(config: any, seed: string): { any }
	local list = { { key = Rules.variant(seed) } }
	for _, mutation in config.mutations do
		table.insert(list, { key = Rules.variant(seed, mutation.id), mutation = mutation.id })
	end
	return list
end

-- A seed's set is complete once every variant was harvested: its crops sell for more.
function Rules.setComplete(config: any, data: any, seed: string): boolean
	for _, variant in Rules.variants(config, seed) do
		if not data.index[variant.key] then
			return false
		end
	end
	return true
end

-- Index entries found and the total, for the HUD's completion %.
function Rules.indexProgress(config: any, data: any): (number, number)
	local found, total = 0, 0
	for _, seed in config.seeds do
		for _, variant in Rules.variants(config, seed.id) do
			total += 1
			found += if data.index[variant.key] then 1 else 0
		end
	end
	return found, total
end

-- A 1%-or-rarer mutation is announced to the whole server (show-off, social proof).
function Rules.announces(config: any, mutation: string?): boolean
	for _, entry in config.mutations do
		if entry.id == mutation then
			return entry.chance <= 0.01
		end
	end
	return false
end

-- A crop's sell price, with the set bonus once `data` completed its seed's set; one whose
-- seed left the spec is worth nothing.
function Rules.value(config: any, crop: any, data: any?): number
	local seed = Rules.seed(config, crop.seed)
	if not seed then
		return 0
	end
	local mult = 1
	for _, mutation in config.mutations do
		if mutation.id == crop.mutation then
			mult = mutation.mult
		end
	end
	if data and Rules.setComplete(config, data, crop.seed) then
		mult *= 1 + config.index.setBonus
	end
	if data then
		mult *= Rules.compostMult(config, data)
	end
	return math.floor(seed.sellValue * mult)
end

-- Sells every crop at the stand through the economy ledger; returns the coins earned.
-- `boost`: live-config events' earning bonus (LiveOps `event` multipliers), +1 = double.
function Rules.sell(config: any, economy: any, owner: any, data: any, boost: number?): number
	local total = 0
	for _, crop in data.crops do
		total += Rules.value(config, crop, data)
	end
	total = math.floor(total * (1 + (boost or 0)))
	if total == 0 then
		return 0
	end
	local ok =
		economy:apply(owner, data, { currency = config.coins, amount = total, reason = "Sell" })
	if not ok then
		return 0
	end
	data.crops = {}
	return total
end

-- Refills the shop to the spec's stock once its timer is due, or at once when `force` is
-- set by the Restock Now product. data.shop = { stock = { [id] = n }, restockAt }.
function Rules.restock(config: any, data: any, now: number, force: boolean?): boolean
	local shop = data.shop
	if not force and now < shop.restockAt then
		return false
	end
	for _, seed in config.seeds do
		shop.stock[seed.id] = seed.stock
	end
	shop.restockAt = now + config.restockSeconds
	return true
end

-- Buys one seed from the shop through the economy ledger.
function Rules.buySeed(
	config: any,
	economy: any,
	owner: any,
	data: any,
	id: string,
	now: number
): (boolean, string?)
	local seed = Rules.seed(config, id)
	if not seed then
		return false, "unknown seed"
	end
	Rules.restock(config, data, now)
	if (data.shop.stock[id] or 0) < 1 then
		return false, "sold out"
	end
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.coins, amount = -seed.cost, reason = "Seed" }
	)
	if ok then
		data.shop.stock[id] -= 1
		data.seeds[id] = (data.seeds[id] or 0) + 1
	end
	return ok, reason
end

-- The next plot expansion's price, or nil once the plot is fully expanded.
function Rules.expansionCost(config: any, data: any): number?
	local bought = data.extraSlots // config.expansion.slots
	return if bought < config.expansion.max then config.expansion.cost * (bought + 1) else nil
end

function Rules.expand(config: any, economy: any, owner: any, data: any): (boolean, string?)
	local cost = Rules.expansionCost(config, data)
	if not cost then
		return false, "fully expanded"
	end
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.coins, amount = -(cost :: number), reason = "Expand" }
	)
	if ok then
		data.extraSlots += config.expansion.slots
	end
	return ok, reason
end

-- Compost: an endless sell-price upgrade once the plot is fully expanded. Level n costs cost * n
-- (rising with the income it adds, so a buy stays in reach) and adds `bonus` to every crop's price.
function Rules.compostCost(config: any, data: any): number?
	local compost = config.compost
	if not compost or Rules.expansionCost(config, data) then
		return nil
	end
	return compost.cost * ((data.compost or 0) + 1)
end

function Rules.compostMult(config: any, data: any): number
	return 1 + (if config.compost then config.compost.bonus else 0) * (data.compost or 0)
end

function Rules.addCompost(config: any, economy: any, owner: any, data: any): (boolean, string?)
	local cost = Rules.compostCost(config, data)
	if not cost then
		return false, "no compost yet"
	end
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.coins, amount = -(cost :: number), reason = "Compost" }
	)
	if ok then
		data.compost = (data.compost or 0) + 1
	end
	return ok, reason
end

-- The weather event running at `now`, or nil. Pure in time, so every server agrees.
function Rules.weather(config: any, now: number): any
	local weather = config.weather
	if now % weather.every >= weather.lasts then
		return nil
	end
	return weather.events[(now // weather.every) % #weather.events + 1]
end

-- Pass perks from `owns(passId)`: extra beds (perk.slots) and the growth factor (perk.growth).
function Rules.perks(config: any, owns: (number) -> boolean): (number, number)
	local slots, growth = 0, 1
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			slots += pass.perk.slots or 0
			growth *= pass.perk.growth or 1
		end
	end
	return slots, growth
end

-- The variant key of every crop waiting to be sold (what the trade panel can offer).
function Rules.cropKeys(data: any): { string }
	local keys = {}
	for _, crop in data.crops do
		table.insert(keys, Rules.variant(crop.seed, crop.mutation))
	end
	return keys
end

-- What the owner's HUD shows: their own garden, shop and the weather, never other players'.
function Rules.view(config: any, data: any, bonus: number, now: number): { [string]: any }
	local weather = Rules.weather(config, now)
	return {
		seeds = data.seeds,
		beds = data.beds,
		crops = #data.crops,
		cropKeys = Rules.cropKeys(data),
		shop = data.shop,
		slots = Rules.slots(config, data, bonus),
		expansionCost = Rules.expansionCost(config, data),
		compostCost = Rules.compostCost(config, data),
		compost = data.compost or 0,
		dry = data.dry or 0,
		weather = weather and weather.id,
		index = data.index,
	}
end

-- The HUD's daily reward: claimable today (`streak` from DailyStreak.next, 0 once claimed),
-- or tomorrow's day and reward as a preview so there is always a reason to come back.
function Rules.daily(config: any, data: any, streak: number): { [string]: any }
	local day = if streak > 0 then streak else (data.daily and data.daily.streak or 0) + 1
	local rewards = if config.liveops and config.liveops.streak
		then config.liveops.streak.rewards
		else config.daily.rewards
	return { ready = streak > 0, day = day, reward = rewards[(day - 1) % #rewards + 1] }
end

-- Gives `owner` the first free plot (plots[i] is its owner or false); one plot per owner.
function Rules.claim(plots: { any }, owner: any): number?
	if table.find(plots, owner) then
		return nil
	end
	local index = table.find(plots, false)
	if index then
		plots[index] = owner
	end
	return index
end

-- Frees the owner's plot when they leave; returns its index.
function Rules.release(plots: { any }, owner: any): number?
	local index = table.find(plots, owner)
	if index then
		plots[index] = false
	end
	return index
end

-- Where bed `bed` sits on its 80-stud plot, as an (x, z) offset from the plot's centre: rows
-- of six 8-stud patches behind the sell stand (z = -36), so 24 beds fit with room to walk.
function Rules.bedOffset(bed: number): (number, number)
	local col, row = (bed - 1) % 6, (bed - 1) // 6
	return (col - 2.5) * 11, row * 11 - 20
end

-- A plant's height in studs at `progress`: a sprout at 0.5 rising to 4 when ripe.
function Rules.plantHeight(progress: number): number
	return 0.5 + 3.5 * math.clamp(progress, 0, 1)
end

-- The next garden to visit after `current` among `hosts` (user ids in the server), skipping
-- `me` and wrapping around; nil when nobody else is here.
function Rules.nextHost(hosts: { number }, me: number, current: number?): number?
	local sorted = table.clone(hosts)
	table.sort(sorted)
	local first = nil
	for _, id in sorted do
		if id ~= me then
			first = first or id
			if current and id > current then
				return id
			end
		end
	end
	return first
end

-- A bed's HUD text: empty, growing with its percentage, or ready to harvest.
function Rules.label(config: any, planting: any, now: number): (string, boolean)
	if not planting then
		return "Empty", false
	end
	local seed = Rules.seed(config, planting.seed)
	local name = if seed then seed.name else planting.seed
	local progress = Rules.progress(planting, now)
	if progress >= 1 then
		return `Harvest {name}`, true
	end
	return `{name} {math.floor(progress * 100)}%`, false
end

-- Action product handlers for Monetization (#3): Receipts runs them with the save it records
-- the purchase in, so they are pure and never yield. `now` is the server clock.
function Rules.actions(config: any, now: () -> number): { [string]: (any, any, any) -> boolean }
	return {
		restock = function(_, data)
			return Rules.restock(config, data, now(), true)
		end,
	}
end

-- Save migrations: v2 added the crop index, seeded from crops still waiting to be sold.
Rules.migrations = {
	[1] = function(data: any): any
		data.index = data.index or {}
		for _, crop in data.crops or {} do
			data.index[Rules.variant(crop.seed, crop.mutation)] = true
		end
		return data
	end,
	-- v3 holds the daily streak (LiveOps.defaults); a save that already claimed one keeps it.
	[2] = function(data: any): any
		data.daily = data.daily or { day = -1, streak = 0 }
		return data
	end,
}

function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return {
		currencies = currencies,
		seeds = {},
		beds = {},
		crops = {},
		index = {},
		extraSlots = 0,
		shop = { stock = {}, restockAt = 0 },
		daily = { day = -1, streak = 0 },
	}
end

return Rules
