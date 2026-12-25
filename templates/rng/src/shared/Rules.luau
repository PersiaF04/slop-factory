--!strict
-- Pure rng rules: published "1 in N" odds, luck stacking with a cap, and rolls with a pity
-- counter. data.dry counts rolls in a row below the pity rarity; data.potions holds the
-- expiry times of active luck potions. Shared by server and client (display only there).

local Rules = {}

-- Position of a rarity in the spec's list (1 is the most common).
function Rules.rank(config: any, rarity: string): number
	for index, entry in config.collection.rarities do
		if entry.name == rarity then
			return index
		end
	end
	error(`unknown rarity {rarity}`)
end

-- The pity roll's pool as a Collectibles spec: the pity rarity and every rarer one.
-- pity.after must be a whole number of rolls (1 would make every roll a pity roll).
function Rules.pitySpec(config: any): any
	local after = config.pity.after
	assert(type(after) == "number" and after >= 1 and after % 1 == 0, "bad pity.after")
	local floor = Rules.rank(config, config.pity.rarity)
	local rarities, items = {}, {}
	for index, rarity in config.collection.rarities do
		if index >= floor then
			table.insert(rarities, rarity)
		end
	end
	for _, item in config.collection.collectibles do
		if Rules.rank(config, item.rarity) >= floor then
			table.insert(items, item)
		end
	end
	return { rarities = rarities, collectibles = items }
end

-- "1 in N" rows for the in-game odds board, from (luck-boosted) weights.
-- The chance (0-1) of rolling `rarity` under `weights` (Odds.weights at the player's luck),
-- for the title-card rule (Style.showsTitleCard).
function Rules.chance(weights: { any }, rarity: string): number
	local total, mine = 0, 0
	for _, entry in weights do
		total += entry.weight
		mine += if entry.name == rarity then entry.weight else 0
	end
	return mine / total
end

function Rules.oneIn(weights: { any }): { { name: string, n: number, text: string } }
	local total = 0
	for _, rarity in weights do
		total += rarity.weight
	end
	local rows = {}
	for _, rarity in weights do
		local n = math.max(1, math.floor(total / rarity.weight + 0.5))
		table.insert(rows, { name = rarity.name, n = n, text = `{rarity.name} 1 in {n}` })
	end
	return rows
end

-- Current luck: 1 plus every unexpired potion's bonus and the set bonuses, times owned luck
-- passes, capped.
-- Expired potions are dropped from data.potions.
function Rules.luck(config: any, data: any, now: number, owns: (passId: number) -> boolean): number
	local active = {}
	for _, expiry in data.potions do
		if expiry > now then
			table.insert(active, expiry)
		end
	end
	data.potions = active
	local luck = 1 + #active * config.luck.potion.bonus + Rules.setLuck(config, data.index)
	for _, pass in config.monetization.passes do
		if owns(pass.id) and pass.perk.luck then
			luck *= pass.perk.luck
		end
	end
	return math.min(config.luck.max, luck)
end

-- Collection sets (#295 collection pull): every wisp of one rarity found completes that set
-- for a permanent SET_LUCK luck, earned only by rolling. Sets in rarity order, with progress.
Rules.SET_LUCK = 0.1
function Rules.sets(config: any, index: { [string]: number }): { any }
	local sets = {}
	for _, rarity in config.collection.rarities do
		local set = { rarity = rarity.name, found = 0, total = 0 }
		for _, item in config.collection.collectibles do
			if item.rarity == rarity.name then
				set.total += 1
				set.found += if index[item.id] then 1 else 0
			end
		end
		if set.total > 0 then
			table.insert(sets, set)
		end
	end
	return sets
end
function Rules.setLuck(config: any, index: { [string]: number }): number
	local luck = 0
	for _, set in Rules.sets(config, index) do
		luck += if set.found == set.total then Rules.SET_LUCK else 0
	end
	return luck
end
-- The HUD's set line: the unfinished set expected soonest (missing wisps over the rarity's
-- chance) and what it pays, or all sets done.
function Rules.setLine(config: any, index: { [string]: number }): string
	local done, best, soonest = 0, nil, math.huge
	for _, set in Rules.sets(config, index) do
		local rolls = (set.total - set.found) / Rules.chance(config.collection.rarities, set.rarity)
		if set.found == set.total then
			done += 1
		elseif rolls < soonest then
			best, soonest = set, rolls
		end
	end
	local bonus = `+{math.floor(done * Rules.SET_LUCK * 100 + 0.5)}% luck`
	if not best then
		return `All sets done: {bonus}`
	end
	return `Set {best.rarity} {best.found}/{best.total}: +{math.floor(Rules.SET_LUCK * 100 + 0.5)}% luck (now {bonus})`
end

-- The Luck Potion product's action: one more potion, running from `now`.
function Rules.grantPotion(config: any, data: any, now: number): boolean
	table.insert(data.potions, now + config.luck.potion.seconds)
	return true
end

-- Action product handlers for Monetization (#3): Receipts runs them with the save it records
-- the purchase in, so they are pure and never yield. `now` is the server clock. `allowed`
-- (player) says, without yielding, whether the player may buy a paid random item (#320); a
-- refused potion stays NotProcessedYet, and Roblox refunds it if it is never granted.
function Rules.actions(
	config: any,
	now: () -> number,
	allowed: ((player: any) -> boolean)?
): { [string]: (any, any, any) -> boolean }
	return {
		potion = function(player, data)
			return (not allowed or allowed(player)) and Rules.grantPotion(config, data, now())
		end,
	}
end

-- One roll. `pools` = { all, pity } Collections (Collectibles.new of the collection and of
-- Rules.pitySpec); `draw(pool)` rolls one with server RNG and luck (Odds.roll). The roll
-- that would make data.dry reach pity.after draws from the pity pool; any result at or
-- above the pity rarity resets the counter. The item joins the collection index
-- (data.index[id] = times rolled).
function Rules.roll(config: any, pools: any, data: any, draw: (pool: any) -> any): any
	local pool = if data.dry + 1 >= config.pity.after then pools.pity else pools.all
	local item = draw(pool)
	if Rules.rank(config, item.rarity) >= Rules.rank(config, config.pity.rarity) then
		data.dry = 0
	else
		data.dry += 1
	end
	data.index[item.id] = (data.index[item.id] or 0) + 1
	return item
end

-- Promo moments for a roll the server made (#326): "rare-pull" at the pity rarity or rarer,
-- "milestone" when a new wisp brings the index to a multiple of INDEX_STEP or completes it.
Rules.INDEX_STEP = 5
function Rules.moments(config: any, data: any, item: any): { string }
	local kinds = {}
	if Rules.rank(config, item.rarity) >= Rules.rank(config, config.pity.rarity) then
		table.insert(kinds, "rare-pull")
	end
	local found = 0
	for _ in data.index do
		found += 1
	end
	local total = #config.collection.collectibles
	if data.index[item.id] == 1 and (found % Rules.INDEX_STEP == 0 or found == total) then
		table.insert(kinds, "milestone")
	end
	return kinds
end

-- Equips a rolled wisp (one in the collection index); false if it was never rolled.
function Rules.equip(data: any, id: string): boolean
	if not data.index[id] or data.equipped == id then
		return false
	end
	data.equipped = id
	return true
end

-- After a roll, the new wisp is equipped when nothing is or it outranks the equipped one
-- (rarer, or as rare and worth more), so players always wear their best by default.
function Rules.better(config: any, collection: any, data: any, item: any): boolean
	local current = data.equipped and collection.byId[data.equipped]
	if not current then
		return true
	end
	local a, b = Rules.rank(config, item.rarity), Rules.rank(config, current.rarity)
	return a > b or (a == b and item.value > current.value)
end

-- Orbit effect colour per rarity rank, dull to bright (RGB 0-255); past the end, the last.
Rules.GLOW = {
	{ 200, 200, 200 },
	{ 105, 219, 124 },
	{ 77, 171, 247 },
	{ 204, 93, 232 },
	{ 255, 212, 59 },
}
function Rules.glow(config: any, rarity: string): { number }
	return Rules.GLOW[math.min(#Rules.GLOW, Rules.rank(config, rarity))]
end

-- HUD string table (English source text; Roblox translation matches it).
Rules.TEXT = { prompt = "Roll for a wisp!", roll = "Roll", on = "Auto: on", off = "Auto: off" }
function Rules.rolled(item: any): string
	return `You rolled {item.name} ({item.rarity})!`
end

-- HUD texts: the luck and pity readout, and a collection index entry (unrolled wisps stay
-- hidden but show their rarity; "* " marks the equipped one).
function Rules.status(config: any, luck: number, dry: number): string
	return `Luck x{luck}  Pity {dry}/{config.pity.after}`
end
function Rules.entry(item: any, count: number?, equipped: string?): string
	if not count then
		return `??? ({item.rarity})`
	end
	return `{if item.id == equipped then "* " else ""}{item.name} x{count}`
end

-- Server-wide show-off: a roll whose base chance (no luck) is at most ANNOUNCE (1%) is
-- announced to everyone else in the server, so a rare pull is social proof, not a private
-- moment. Base odds keep it rare however much luck the roller stacks.
Rules.ANNOUNCE = 0.01
function Rules.announces(config: any, rarity: string): boolean
	return Rules.chance(config.collection.rarities, rarity) <= Rules.ANNOUNCE
end
function Rules.announce(who: string, item: any): string
	return `{who} rolled {item.name} ({item.rarity})!`
end

-- Game feel for a roll (#295): a pull at or under WOW chance (the pity tier and rarer) is the
-- wow, a first find pops as a reward, the dud that brings the pity meter (`dry`, after the roll)
-- to NEAR_MISS is the comedy wobble ("so close"), anything else is a light tap. Never a purchase
-- prompt.
Rules.WOW = 0.05
Rules.NEAR_MISS = 0.8
-- The near-miss is the comedy block's funny fail, said on the banner with the pity still to go.
function Rules.nearMiss(config: any, dry: number): string
	return `So close! Your wisp sighs and deflates. {config.pity.rarity} or rarer in {config.pity.after - dry}`
end
function Rules.rollFeel(config: any, rarity: string, firstFind: boolean, dry: number): string
	if Rules.chance(config.collection.rarities, rarity) <= Rules.WOW then
		return "wow"
	elseif firstFind then
		return "reward"
	elseif dry == math.ceil(config.pity.after * Rules.NEAR_MISS) then
		return "fail" -- once per pity window: the dud that brings the meter to NEAR_MISS
	end
	return "tap"
end

-- HUD goals: always a next goal reachable in about 2 minutes, plus a longer one.
-- Short: the first roll, then the likeliest unrolled wisp when it is due within
-- GOAL_SECONDS of rolling, else the pity guarantee (at most pity.after rolls away).
-- Long: complete the index, then roll every wisp `n` times (n doubles each lap).
Rules.GOAL_SECONDS = 120
Rules.GOALS = {
	first = "Roll your first wisp",
	find = "Next: find %s (1 in %d)",
	pity = "%s or rarer in %d rolls",
	index = "Index %d/%d: find them all",
	lap = "Roll every wisp x%d: %d/%d",
}
-- The third value is the seconds to the short goal at one roll per roll.seconds (expected rolls
-- for a find, the pity countdown otherwise), which the playtest bot holds to the bar.
function Rules.goals(
	config: any,
	index: { [string]: number },
	dry: number
): (string, string, number)
	local items = config.collection.collectibles
	if next(index) == nil then
		return Rules.GOALS.first, string.format(Rules.GOALS.index, 0, #items), config.roll.seconds
	end
	local rows = {}
	for _, row in Rules.oneIn(config.collection.rarities) do
		rows[row.name] = row.n
	end
	local best, found = nil, 0
	for _, item in items do
		if index[item.id] then
			found += 1
		elseif not best or rows[item.rarity] < rows[best.rarity] then
			best = item
		end
	end
	local short = string.format(Rules.GOALS.pity, config.pity.rarity, config.pity.after - dry)
	local seconds = (config.pity.after - dry) * config.roll.seconds
	if best and rows[best.rarity] * config.roll.seconds <= Rules.GOAL_SECONDS then
		short = string.format(Rules.GOALS.find, best.name, rows[best.rarity])
		seconds = rows[best.rarity] * config.roll.seconds
	end
	if found < #items then
		return short, string.format(Rules.GOALS.index, found, #items), seconds
	end
	local lap = math.huge
	for _, item in items do
		lap = math.min(lap, index[item.id])
	end
	local n, done = 2, 0
	while n <= lap do
		n *= 2
	end
	for _, item in items do
		done += if index[item.id] >= n then 1 else 0
	end
	return short, string.format(Rules.GOALS.lap, n, done, #items), seconds
end

function Rules.goalLines(config: any, index: { [string]: number }, dry: number): string
	local short, long = Rules.goals(config, index, dry)
	return `{short}\n{long}\n{Rules.setLine(config, index)}`
end

-- Framework LiveOps options (Config.liveops, Config.returns): the daily streak pays
-- returns.daily[streak] free Luck Potions (an rng spec has no currencies, so the factory gives
-- it no streak of its own), plus the spec's live events.
function Rules.liveops(liveops: any?, returns: any): any
	local events = if liveops then liveops.events else nil
	return {
		streak = { currency = "potions", rewards = returns.daily, resetHour = 0 },
		events = events or {},
	}
end

-- The wallet LiveOps pays the streak into: each potion starts now (`now()`, unix seconds).
function Rules.potionWallet(config: any, now: () -> number): any
	return {
		apply = function(_self: any, _owner: any, data: any, grant: any): (boolean, string?)
			for _ = 1, grant.amount do
				Rules.grantPotion(config, data, now())
			end
			return true, nil
		end,
	}
end

function Rules.streak(day: number, potions: number): string
	return `Day {day} streak: {potions} free Luck Potion{if potions == 1 then "" else "s"}!`
end

-- Odds board rows: "Rare 1 in 50 (2.00%)" from Odds.rows (exactly 100%) and Rules.oneIn.
function Rules.board(rows: { any }, oneIn: { any }): { string }
	local texts = {}
	for index, row in rows do
		local pct = string.format("%d.%02d%%", row.hundredths // 100, row.hundredths % 100)
		table.insert(texts, `{oneIn[index].text} ({pct})`)
	end
	return texts
end

-- The Robux product with the potion action, if the game sells one.
function Rules.potionProduct(config: any): any?
	for _, product in config.monetization.products do
		if product.grant.action == "potion" then
			return product
		end
	end
	return nil
end

-- Rolls are free, but a Robux Luck Potion changes their odds, so while one is active the
-- roll is a paid random item (#320, docs/decisions.md). Without a save (the static odds gate)
-- it counts as paid whenever the game sells a potion.
function Rules.rollSources(config: any, data: any?, now: number?): { any }
	local paid = Rules.potionProduct(config) ~= nil
	if paid and data then
		paid = false
		for _, expiry in data.potions do
			paid = paid or expiry > (now :: number)
		end
	end
	return { { name = config.name, rarities = config.collection.rarities, paid = paid } }
end

-- A player may roll again once roll.seconds have passed since `last` (server clock).
function Rules.ready(config: any, last: number?, now: number): boolean
	return last == nil or now - last >= config.roll.seconds
end

-- Auto Roll is on when the player owns a pass with perk.autoRoll and has switched it on.
function Rules.autoRolls(config: any, on: boolean, owns: (passId: number) -> boolean): boolean
	for _, pass in config.monetization.passes do
		if on and pass.perk.autoRoll and owns(pass.id) then
			return true
		end
	end
	return false
end

-- Overnight wisps (#295 return hook): time away since data.seenAt earns OFFLINE.perHour free
-- rolls an hour, capped at OFFLINE.maxHours, rolled through Rules.roll (so they fill the index
-- and the pity meter like any roll). Moves data.seenAt to `now`; a first visit or a clock
-- that went backwards earns none. Returns how many rolled and the rarest of them.
Rules.OFFLINE = { perHour = 4, maxHours = 8 }
function Rules.offline(
	config: any,
	pools: any,
	data: any,
	now: number,
	draw: (any) -> any
): (number, any?)
	local away = if data.seenAt then math.max(0, now - data.seenAt) else 0
	data.seenAt = now
	local rolls = math.floor(math.min(away / 3600, Rules.OFFLINE.maxHours) * Rules.OFFLINE.perHour)
	local best = nil
	for _ = 1, rolls do
		local item = Rules.roll(config, pools, data, draw)
		if not best or Rules.rank(config, item.rarity) > Rules.rank(config, best.rarity) then
			best = item
		end
	end
	return rolls, best
end
function Rules.awayText(rolls: number, best: any): string
	return `While you were away your wisps rolled {rolls} times. Best: {best.name} ({best.rarity})!`
end

-- Defaults for a new save.
function Rules.defaults(): { [string]: any }
	return { index = {}, dry = 0, potions = {} }
end

return Rules
