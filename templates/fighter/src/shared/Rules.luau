--!strict
-- Pure fighter rules: server-paced stat training, ranks by total stats and technique unlocks.
-- data.stats[stat] counts training points; data.trainedAt is the server time of the last train.

local Rules = {}

-- Top-bar menu labels (#730): each opens one panel, and only one panel is open at a time.
Rules.MENU_TEXT = { board = "Board", daily = "Daily", settings = "Settings", ranks = "Ranks" }

-- Trains one stat. The server passes its own clock and multiplier (passes, events); a train
-- inside the cooldown, or of an unknown stat, does nothing.
function Rules.train(
	config: any,
	data: any,
	stat: string,
	now: number,
	multiplier: number
): (boolean, string?)
	if not table.find(config.stats, stat) then
		return false, "unknown stat"
	end
	if
		data.trainedAt
		and now - data.trainedAt < config.train.cooldown
		and now >= data.trainedAt
	then
		return false, "too fast"
	end
	data.stats = data.stats or {}
	data.stats[stat] = (data.stats[stat] or 0) + config.train.gain * math.max(1, multiplier)
	data.trainedAt = now
	return true
end

-- Training multiplier from owned passes (`owns(passId)`); perks multiply together.
function Rules.perks(config: any, owns: (number) -> boolean): number
	local train = 1
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			train *= pass.perk.train or 1
		end
	end
	return train
end

function Rules.total(config: any, data: any): number
	local total = 0
	for _, stat in config.stats do
		total += data.stats and data.stats[stat] or 0
	end
	return total
end

-- The highest rank whose total is met.
function Rules.rank(config: any, total: number): any
	local reached = config.ranks[1]
	for _, rank in config.ranks do
		if total >= rank.total then
			reached = rank
		end
	end
	return reached
end

-- Techniques whose stat has reached their requirement, in config order.
function Rules.techniques(config: any, data: any): { any }
	local unlocked = {}
	for _, technique in config.techniques do
		if (data.stats and data.stats[technique.stat] or 0) >= technique.requires then
			table.insert(unlocked, technique)
		end
	end
	return unlocked
end

-- data.gear counts the gear bought so far, in config order (nil on older saves means none).
-- The training multiplier it adds up to:
function Rules.gearMultiplier(config: any, data: any): number
	local multiplier = 1
	for i = 1, math.min(data.gear or 0, #config.gear) do
		multiplier += config.gear[i].gain
	end
	return multiplier
end

-- Buys the next piece of gear with coins (server only; the intent names it, so a double tap
-- cannot buy two). `economy` refuses the spend when coins are short.
function Rules.buyGear(
	config: any,
	economy: any,
	owner: any,
	data: any,
	id: string
): (boolean, string?)
	local piece = config.gear[(data.gear or 0) + 1]
	if not piece or piece.id ~= id then
		return false, "not the next gear"
	end
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.coins, amount = -piece.cost, reason = "Gear" }
	)
	if ok then
		data.gear = (data.gear or 0) + 1
	end
	return ok, reason
end

-- The framework DailyStreak config for the spec's streak coins.
function Rules.daily(config: any): any
	return { currency = config.coins, rewards = config.returns.daily }
end

-- Whole coins for the time away since data.seenAt (capped at `maxHours`), and the clock moved
-- to `now`. A first visit (no seenAt) or a clock that went backwards pays nothing.
function Rules.offline(config: any, data: any, now: number): number
	local away = if data.seenAt then math.max(0, now - data.seenAt) else 0
	data.seenAt = now
	local hours = math.min(away / 3600, config.returns.offline.maxHours)
	return math.floor(hours * config.returns.offline.perHour)
end

-- The timed event at `now` (unix seconds): its training boost (0 when off) and the seconds
-- until it ends, or until the next one starts.
function Rules.event(config: any, now: number): (number, number)
	local event = config.returns.event
	local period, lasts = event.every * 3600, event.lasts * 60
	local into = now % period
	if into < lasts then
		return event.boost, lasts - into
	end
	return 0, period - into
end

-- Ascension (prestige): at `total * (1 + growth * ascensions)` stats a fighter may reset every
-- stat to 0 for a lasting `bonus` on training per ascension. Coins, gear and earned tiers stay.
-- The need grows as the bonus does (linearly), so a late prestige loop never stalls (tools/sim).
function Rules.ascendNeed(config: any, data: any): number
	local ascension = config.ascension
	return math.floor(ascension.total * (1 + ascension.growth * (data.ascensions or 0)))
end

function Rules.ascendMultiplier(config: any, data: any): number
	return 1 + config.ascension.bonus * (data.ascensions or 0)
end

function Rules.ascend(config: any, data: any): (boolean, string?)
	if Rules.total(config, data) < Rules.ascendNeed(config, data) then
		return false, "not enough stats"
	end
	for _, stat in config.stats do
		data.stats[stat] = 0
	end
	data.ascensions = (data.ascensions or 0) + 1
	return true
end

-- The transformation still to earn by total: the one form, or the first tier not yet unlocked
-- (nil while that tier waits on a raid milestone rather than stats).
local function formGoal(config: any, data: any, total: number): any?
	local form = config.transformation
	if form.total then
		return if total < form.total
			then { name = form.name, have = total, need = form.total }
			else nil
	end
	local unlocked = data.transform and data.transform.unlocked or {}
	for _, tier in form.tiers or {} do
		if not unlocked[tier.id] then
			local need = tier.unlock and tier.unlock.total
			return if need and total < need
				then { name = tier.name, have = total, need = need }
				else nil
		end
	end
	return nil
end

-- The HUD's two goals (#295): `next` is the nearest unmet milestone (a technique by its stat,
-- the next rank by total, or the next gear by coins), `long` the further of the next rank and
-- the transformation (the rank after when that is `next`), or the next ascension when nearer;
-- an ascension already in reach is `next`. Each is { name, have, need, stat? }; nil once all are met.
function Rules.goals(config: any, data: any): { next: any?, long: any? }
	local total = Rules.total(config, data)
	local ranks = {}
	for _, r in config.ranks do
		if r.total > total then
			table.insert(ranks, { name = r.name, have = total, need = r.total })
		end
	end
	local nearest: any, rank = nil, ranks[1]
	local candidates = { rank }
	for _, technique in config.techniques do
		local have = data.stats and data.stats[technique.stat] or 0
		if have < technique.requires then
			table.insert(candidates, {
				name = technique.name,
				have = have,
				need = technique.requires,
				stat = technique.stat,
			})
		end
	end
	local piece = config.gear[(data.gear or 0) + 1]
	if piece then
		local coins = data.currencies and data.currencies[config.coins] or 0
		table.insert(
			candidates,
			{ name = piece.name, have = math.min(coins, piece.cost), need = piece.cost }
		)
	end
	local need = Rules.ascendNeed(config, data)
	local ascend = { name = config.ascension.name, have = math.min(total, need), need = need }
	if total >= need then
		table.insert(candidates, ascend) -- ready now: the nearest goal there is
	end
	for _, goal in candidates do
		if not nearest or goal.need - goal.have < nearest.need - nearest.have then
			nearest = goal
		end
	end
	local long, form = rank, formGoal(config, data, total)
	if form and (not long or form.need > long.need) then
		long = form
	end
	if long == nearest then
		long = ranks[2]
	end
	if nearest ~= ascend and (not long or need < long.need) then
		long = ascend -- the next ascension is the session goal once it is the nearer one
	end
	return { next = nearest, long = long }
end

-- Game-feel moments between two HUD views (nil before the first): stat points gained, coins
-- spent on gear, a rank up, a technique unlocked or an ascension (each a "wow").
function Rules.moments(prev: any?, now: any): { [string]: any }
	if not prev then
		return {}
	end
	return {
		trained = if now.total > prev.total then now.total - prev.total else nil, -- ascend: nil
		gear = now.gear > prev.gear,
		rankUp = now.rank ~= prev.rank,
		unlocked = #now.techniques > #prev.techniques,
		ascended = now.ascensions > prev.ascensions,
	}
end

-- Power board rows for the HUD: the top `shown` entries ({ rank, name, score }), then the
-- viewer's own row with the points that pass the next fighter above, a "one more" goal.
function Rules.boardRows(entries: { any }, viewer: any, shown: number): { string }
	local rows, listed, above = {}, false, nil
	for _, entry in entries do
		listed = listed or entry.userId == viewer.userId
		above = if entry.score > viewer.score then entry else above
		if entry.rank <= shown then
			table.insert(rows, `#{entry.rank} {entry.name} {entry.score}`)
		end
	end
	if listed and #entries <= shown then
		return rows
	end
	local gap = if above then `  +{above.score - viewer.score + 1} → #{above.rank}` else ""
	table.insert(rows, `▶ {viewer.name} {viewer.score}{gap}`)
	return rows
end

-- A fresh save: no coins, untrained stats and no timers.
function Rules.defaults(config: any): { [string]: any }
	local currencies, stats = {}, {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	for _, stat in config.stats do
		stats[stat] = 0
	end
	return {
		currencies = currencies,
		stats = stats,
		trainedAt = 0,
		hitAt = 0,
		transformedAt = 0,
		daily = { day = -1, streak = 0 }, -- LiveOps streak, never claimed on a fresh save
	}
end

-- What the HUD shows: stats, total, rank, unlocked technique ids, the last tier, gear owned
-- and the two goals.
function Rules.view(config: any, data: any): { [string]: any }
	local total = Rules.total(config, data)
	local rank = Rules.rank(config, total)
	local techniques = {}
	for _, technique in Rules.techniques(config, data) do
		table.insert(techniques, technique.id)
	end
	return {
		stats = data.stats,
		total = total,
		rank = rank.id,
		rankName = rank.name,
		techniques = techniques,
		transformedAt = data.transformedAt or 0,
		tier = data.transform and data.transform.tier, -- the tier started last
		gear = data.gear or 0,
		ascensions = data.ascensions or 0,
		streak = data.daily and data.daily.streak or 0,
		goals = Rules.goals(config, data),
	}
end

return Rules
