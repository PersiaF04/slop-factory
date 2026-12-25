--!strict
-- Pure raise rules: care stat decay (with the offline cap), growth stages and evolution.
-- data.stats[stat] is 0..care.max; data.growth counts growth points; data.cared[stat] counts
-- care actions per stat; data.evolution is the chosen branch id once evolved; data.sanctuary
-- lists the evolved forms released so far (the lineage, a permanent bonus).

local Rules = {}

-- HUD menu labels (#733), in menu order; `ready` badges a waiting daily reward.
Rules.MENU = {
	shop = "Shop",
	wardrobe = "Wardrobe",
	daily = "Daily",
	settings = "Settings",
	boards = "Top",
	ready = "!",
}
Rules.MENU_ORDER = { "shop", "wardrobe", "daily", "settings", "boards" }

-- Applies `seconds` of decay to every care stat. Offline decay counts at most
-- care.offline.seconds and stops at care.offline.floor (a stat already lower stays put).
-- A clock that went backwards decays nothing.
function Rules.decay(config: any, stats: any, seconds: number, offline: boolean)
	local care = config.care
	seconds = math.max(0, seconds)
	if offline then
		seconds = math.min(seconds, care.offline.seconds)
	end
	for stat, perMinute in care.decay do
		local value = stats[stat] or care.max
		local floor = if offline then math.min(value, care.offline.floor) else 0
		stats[stat] = math.max(floor, value - perMinute * seconds / 60)
	end
end

-- The growth stage reached with `growth` points: the last one whose threshold is met.
function Rules.stage(config: any, growth: number): any
	local reached = config.stages[1]
	for _, stage in config.stages do
		if growth >= stage.growth then
			reached = stage
		end
	end
	return reached
end

-- The evolution branch whose stat got the most care actions; ties go to the first listed.
function Rules.branch(config: any, cared: any): any
	local best, most = nil, -1
	for _, branch in config.evolutions.branches do
		local count = cared[branch.stat] or 0
		if count > most then
			best, most = branch, count
		end
	end
	return best
end

-- Locks in the evolution once growth reaches it; returns the branch when it happens now.
-- An evolved creature never changes branch.
function Rules.evolve(config: any, data: any): any
	if data.evolution or data.growth < config.evolutions.growth then
		return nil
	end
	local branch = Rules.branch(config, data.cared)
	data.evolution = branch.id
	return branch
end

-- What the creature looks like now: its evolution branch, else its stage.
function Rules.form(config: any, data: any): any
	for _, branch in config.evolutions.branches do
		if branch.id == data.evolution then
			return branch
		end
	end
	return Rules.stage(config, data.growth)
end

-- Buys one shop item with coins and uses it: its stat goes up (capped) and counts as care.
function Rules.care(
	config: any,
	economy: any,
	owner: any,
	data: any,
	id: string
): (boolean, string?)
	local item
	for _, candidate in config.items do
		if candidate.id == id then
			item = candidate
		end
	end
	if not item then
		return false, "unknown item"
	end
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.coins, amount = -item.cost, reason = "Care" }
	)
	if ok then
		local value = data.stats[item.stat] or config.care.max
		data.stats[item.stat] = math.min(config.care.max, value + item.amount)
		data.cared[item.stat] = (data.cared[item.stat] or 0) + 1
	end
	return ok, reason
end

-- `seconds` of online growth, scaled by `speed` (the growth pass), only while every stat is
-- at least growth.threshold. Returns the evolution branch if this growth evolved it.
function Rules.grow(config: any, data: any, seconds: number, speed: number): any
	for stat in config.care.decay do
		if (data.stats[stat] or config.care.max) < config.growth.threshold then
			return nil
		end
	end
	data.growth += config.growth.perMinute * math.max(0, seconds) / 60 * speed
	return Rules.evolve(config, data)
end

-- The auto-care pass: tops every stat below `level` up to it. Free, and not counted as care,
-- so it never steers the evolution.
function Rules.autoCare(config: any, data: any, level: number)
	for stat in config.care.decay do
		data.stats[stat] = math.max(data.stats[stat] or config.care.max, level)
	end
end

-- Pass perks from `owns(passId)`: the auto-care level (highest wins) and the growth speed.
function Rules.perks(config: any, owns: (number) -> boolean): (number, number)
	local level, speed = 0, 1
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			level = math.max(level, pass.perk.autoCare or 0)
			speed *= pass.perk.growth or 1
		end
	end
	return level, speed
end

-- The growth needed for the next stage or the evolution, or nil once evolved.
function Rules.nextGrowth(config: any, data: any): number?
	if data.evolution then
		return nil
	end
	for _, stage in config.stages do
		if stage.growth > data.growth then
			return stage.growth
		end
	end
	return config.evolutions.growth
end

-- The stage-up product: jumps to the next stage (or evolves). Granted once per receipt by the
-- caller; an already evolved creature gets full stats instead, so a purchase is never wasted.
function Rules.stageUp(config: any, data: any): boolean
	local target = Rules.nextGrowth(config, data)
	if target then
		data.growth = math.max(data.growth, target)
		Rules.evolve(config, data)
	else
		Rules.autoCare(config, data, config.care.max)
	end
	return true
end

-- The lineage multiplier on coins and growth: 1 plus lineage.bonus per released creature.
function Rules.legacy(config: any, data: any): number
	return 1 + config.lineage.bonus * #data.sanctuary
end

-- Releases an evolved creature to the sanctuary (the prestige): its form joins the lineage and
-- a fresh baby hatches with full stats. Coins are kept, so the next one grows up faster.
function Rules.release(config: any, data: any): (boolean, string?)
	if not data.evolution then
		return false, "not evolved yet"
	end
	table.insert(data.sanctuary, data.evolution)
	data.evolution, data.growth, data.cared = nil, 0, {}
	Rules.autoCare(config, data, config.care.max)
	return true
end

-- Dress-up: buys an accessory once with coins (the coin sink), then wearing it again is free.
-- Others see the worn one on the creature (the show-off).
function Rules.dress(
	config: any,
	economy: any,
	owner: any,
	data: any,
	id: string
): (boolean, string?)
	local accessory
	for _, candidate in config.accessories do
		if candidate.id == id then
			accessory = candidate
		end
	end
	if not accessory then
		return false, "unknown accessory"
	end
	if not data.wardrobe[id] then
		local ok, reason = economy:apply(
			owner,
			data,
			{ currency = config.coins, amount = -accessory.cost, reason = "Dress" }
		)
		if not ok then
			return false, reason
		end
		data.wardrobe[id] = true
	end
	data.wearing = id
	return true
end

-- The accessory the creature wears, or nil.
function Rules.worn(config: any, data: any): any
	for _, accessory in config.accessories do
		if accessory.id == data.wearing then
			return accessory
		end
	end
	return nil
end

-- The timed event: the weekend boost, Saturday 00:00 to Monday 00:00 UTC (as the framework's
-- LiveEvents.weekends preset), else 0. Unix day 0 was a Thursday.
function Rules.event(config: any, now: number): number
	local weekday = (now // 86400 + 4) % 7 -- 0 is Sunday, 6 Saturday
	return if weekday == 0 or weekday == 6 then config.returns.weekend else 0
end

-- Advances the save to `now`. Offline (on join) the capped decay runs and the creature pays
-- the overnight share of its coins for the capped time away; online the
-- stats decay, auto care tops them up to `level`, the creature grows at `speed` and earns
-- coins by its form, all times the lineage plus `boost`. A fresh save (updatedAt 0) only starts its clock. Returns whole coins earned (fractions carry over) and any evolution.
function Rules.tick(
	config: any,
	data: any,
	now: number,
	offline: boolean,
	level: number,
	speed: number,
	boost: number? -- online bonus on coins and growth, e.g. 0.3 for friends in the server
): (number, any)
	local seconds = if data.updatedAt > 0 then math.max(0, now - data.updatedAt) else 0
	data.updatedAt = now
	Rules.decay(config, data.stats, seconds, offline)
	local legacy = Rules.legacy(config, data)
	local perMinute = if data.evolution
		then config.evolutions.coins
		else Rules.stage(config, data.growth).coins
	if offline then
		-- The overnight reward: a share of its form's coins for the capped time away.
		local away = math.min(seconds, config.care.offline.seconds)
		data.income += perMinute * legacy * config.returns.overnight * away / 60
		local whole = math.floor(data.income)
		data.income -= whole
		return whole, nil
	end
	if level > 0 then
		Rules.autoCare(config, data, level)
	end
	legacy += boost or 0
	local evolved = Rules.grow(config, data, seconds, speed * legacy)
	perMinute = if data.evolution
		then config.evolutions.coins
		else Rules.stage(config, data.growth).coins
	data.income += perMinute * legacy * seconds / 60
	local whole = math.floor(data.income)
	data.income -= whole
	return whole, evolved
end

-- The creature's size factor: 1 as a baby, half again per later stage, and once more evolved.
function Rules.scale(config: any, data: any): number
	local index = table.find(config.stages, Rules.stage(config, data.growth)) or 1
	return 1 + 0.5 * (index - 1 + (if data.evolution then 1 else 0))
end

-- What the owner's HUD shows: their own creature's stats, form and progress.
function Rules.view(config: any, data: any): { [string]: any }
	local form = Rules.form(config, data)
	local goal, longGoal = Rules.goals(config, data)
	return {
		stats = data.stats,
		growth = math.floor(data.growth),
		nextGrowth = Rules.nextGrowth(config, data),
		form = form.id,
		formName = form.name,
		lineage = #data.sanctuary,
		bonus = Rules.legacy(config, data),
		canRelease = data.evolution ~= nil,
		wardrobe = data.wardrobe,
		wearing = data.wearing,
		goal = goal,
		longGoal = longGoal,
	}
end

-- The HUD's two goals (#295): a short one, care for the lowest stat with its item, and a long
-- one, the next form and the minutes to it at the lineage pace, or the release once evolved.
function Rules.goals(config: any, data: any): (string, string)
	local low, value = nil, math.huge
	for stat in config.care.decay do
		local level = data.stats[stat] or config.care.max
		if level < value or (level == value and stat < low) then
			low, value = stat, level
		end
	end
	local short = `{low} {math.floor(value)}`
	for _, item in config.items do
		if item.stat == low then
			short = `{item.name} -> {short}`
			break
		end
	end
	if data.evolution then
		return short, config.lineage.name
	end
	local target = Rules.nextGrowth(config, data) :: number
	local name = Rules.branch(config, data.cared).name -- the form its care is steering to
	for _, stage in config.stages do
		if stage.growth == target then
			name = stage.name
		end
	end
	local pace = config.growth.perMinute * Rules.legacy(config, data)
	return short, `{name}: {math.ceil((target - data.growth) / pace)} min`
end

-- What changed between two HUD views, for the client's game feel: `care` the biggest stat gain
-- of at least 1 (auto care's tiny top-ups stay quiet), `evolve` a new stage or evolution,
-- `release` a new lineage, `dress` a new accessory worn, `neglect` a stat that just fell below
-- the growth threshold (the comedy block's flop-over fail).
function Rules.moments(config: any, prev: any, now: any): { [string]: any }
	if not prev then
		return {}
	end
	local moments: { [string]: any } = {
		release = now.lineage > prev.lineage,
		dress = now.wearing ~= prev.wearing and now.wearing ~= "",
	}
	moments.evolve = now.form ~= prev.form and not moments.release
	local threshold, gain = config.growth.threshold, 0
	for stat, value in now.stats do
		local before = prev.stats[stat] or value
		gain = math.max(gain, value - before)
		moments.neglect = moments.neglect or (before >= threshold and value < threshold)
	end
	moments.care = if gain >= 1 and not moments.release then math.floor(gain) else nil
	return moments
end

-- The promo moment (#205) for a HUD change: "evolution" when it just evolved, "milestone" on a
-- new stage; nothing on a release (a fresh baby) or any other change.
function Rules.promoMoment(moments: { [string]: any }, data: any): string?
	if not moments.evolve then
		return nil
	end
	return if data.evolution then "evolution" else "milestone"
end

-- The HUD's growth line, e.g. "Growth 150 / 400", or "Fully grown" once evolved.
function Rules.growthLabel(view: any): string
	if not view.nextGrowth then
		return "Fully grown"
	end
	return `Growth {view.growth} / {view.nextGrowth}`
end

-- Action product handlers for Monetization (#3): Receipts runs them with the save it records
-- the purchase in, so they are pure and never yield.
function Rules.actions(config: any): { [string]: (any, any, any) -> boolean }
	return {
		stageUp = function(_, data)
			return Rules.stageUp(config, data)
		end,
	}
end

function Rules.defaults(config: any): { [string]: any }
	local currencies, stats = {}, {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	for stat in config.care.decay do
		stats[stat] = config.care.max
	end
	return {
		currencies = currencies,
		stats = stats,
		cared = {},
		sanctuary = {},
		daily = { day = -2, streak = 0 }, -- never claimed: the first claim is day 1
		wardrobe = {},
		wearing = "",
		growth = 0,
		income = 0,
		updatedAt = 0,
	}
end

-- Save migrations: v2 added the sanctuary (the lineage), empty for an existing creature;
-- v3 the daily streak, unclaimed; v4 the wardrobe, empty.
Rules.migrations = {
	[1] = function(data: any): any
		data.sanctuary = data.sanctuary or {}
		return data
	end,
	[2] = function(data: any): any
		data.daily = data.daily or { day = -2, streak = 0 }
		return data
	end,
	[3] = function(data: any): any
		data.wardrobe, data.wearing = data.wardrobe or {}, data.wearing or ""
		return data
	end,
}

return Rules
