--!strict
-- Pure rpg rules: class choice, the XP curve, level ups, stat points and what they scale.
-- Shared by server and client (display only there); the server applies every change.

local Rules = {}

Rules.STATS = { "strength", "defence", "speed", "mana" }

local function class(config: any, id: string?): any
	for _, entry in config.classes do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- XP needed to go from `level` to the next one.
function Rules.xpToNext(config: any, level: number): number
	return math.floor(config.xp.base * level ^ config.xp.exponent)
end

-- A new character picks its class once.
function Rules.pickClass(config: any, data: any, id: any): boolean
	if data.class ~= "" or type(id) ~= "string" or class(config, id) == nil then
		return false
	end
	data.class = id
	return true
end

-- Adds XP, levelling up as often as it covers; each level grants stat points. Returns
-- the levels gained. Past maxLevel XP keeps counting toward renown ranks (Rules.renown).
function Rules.addXp(config: any, data: any, amount: number): number
	assert(amount >= 0 and amount % 1 == 0, "bad xp amount")
	local gained = 0
	data.xp += amount
	while data.level < config.xp.maxLevel and data.xp >= Rules.xpToNext(config, data.level) do
		data.xp -= Rules.xpToNext(config, data.level)
		data.level += 1
		data.points += config.statPointsPerLevel
		gained += 1
	end
	return gained
end

-- Puts unspent points into one stat. Rejects unknown stats and bad counts.
function Rules.spend(data: any, stat: any, points: any): boolean
	local known = table.find(Rules.STATS, stat) ~= nil
	if
		not known
		or type(points) ~= "number"
		or points < 1
		or points % 1 ~= 0
		or points > data.points
	then
		return false
	end
	data.points -= points
	data.spent[stat] += points
	return true
end

-- Class base stats plus spent points plus equipped gear (Gear.bonus, same stat order).
function Rules.stats(config: any, data: any, gear: { number }?): { [string]: number }
	local base = class(config, data.class)
	assert(base, "no class picked")
	local stats = {}
	for index, name in Rules.STATS do
		stats[name] = base.stats[index] + data.spent[name] + (if gear then gear[index] else 0)
	end
	return stats
end

-- Renown (#295 endgame): at max level every `xpToNext(maxLevel)` XP is a rank, and each
-- rank adds `perRank` to ability power for good, so kills always build toward something.
Rules.RENOWN = { perRank = 0.02 }

-- The renown rank, and the XP into the next one (0, 0, need below max level).
function Rules.renown(config: any, data: any): (number, number, number)
	local need = Rules.xpToNext(config, config.xp.maxLevel)
	if data.level < config.xp.maxLevel then
		return 0, 0, need
	end
	return data.xp // need, data.xp % need, need
end

-- Game feel: an ability swung with no enemy in reach whiffs, so the hero spins on the spot and
-- plops down (the comedy block's funny fail). The spent cooldown is its only cost, and it plays
-- at most once every WHIFF_SECONDS per player, so mashing the button doesn't spam it.
Rules.WHIFF_SECONDS = 3
function Rules.whiffs(last: number?, now: number): boolean
	return last == nil or now - last >= Rules.WHIFF_SECONDS
end

-- Derived combat numbers for the character.
function Rules.derived(config: any, data: any, gear: { number }?): { [string]: number }
	local stats, scaling = Rules.stats(config, data, gear), config.scaling
	local attack = if class(config, data.class).style == "magic" then stats.mana else stats.strength
	local walk = scaling.walkSpeed
	return {
		maxHealth = scaling.health.base
			+ scaling.health.perLevel * (data.level - 1)
			+ scaling.health.perDefence * stats.defence,
		power = (1 + scaling.power * attack)
			* (1 + (config.renown or Rules.RENOWN).perRank * (Rules.renown(config, data))),
		reduction = stats.defence / (stats.defence + scaling.armour),
		walkSpeed = math.min(walk.max, walk.base + walk.perSpeed * stats.speed),
		maxMana = scaling.mana.base + scaling.mana.perMana * stats.mana,
	}
end

-- What the server rolls, for the odds gate and Odds UI (#93): free gear drops, and each
-- dungeon chest (paid: a Dungeon Key run).
function Rules.rollSources(config: any): { any }
	local sources = { { name = "Gear drops", rarities = config.gear.rarities, paid = false } }
	for _, dungeon in config.dungeons do
		local spec = require("./Dungeon").chestSpec(config, dungeon)
		table.insert(sources, { name = dungeon.name, rarities = spec.rarities, paid = true })
	end
	return sources
end

-- The HUD's two goals (#295), none before a class is picked. `next`: a finished quest to
-- turn in, else the active quest nearest done, else a quest (or bounty) to take at the board,
-- else the level-up, else a dungeon run. `long`: Rules.longGoal. Goal: { kind, name?, have, need }.
function Rules.goals(config: any, data: any): { next: any?, long: any? }
	if data.class == "" then
		return {}
	end
	local best = if data.level >= config.xp.maxLevel
		then nil
		else {
			kind = "level",
			level = data.level + 1,
			have = data.xp,
			need = Rules.xpToNext(config, data.level),
		}
	local turnIn: any, take: any, quested: any = nil, nil, nil
	for _, quest in config.quests do
		local progress = data.quests.active[quest.id]
		local goal = { name = quest.name, have = progress or 0, need = quest.count }
		if progress and progress >= quest.count then
			goal.kind, turnIn = "turnIn", turnIn or goal
		elseif
			progress and (not quested or progress / quest.count > quested.have / quested.need)
		then
			goal.kind, quested = "quest", goal
		elseif not progress and not take and not data.quests.done[quest.id] then
			goal.kind = "take"
			take = if data.level >= quest.level then goal else nil
		end
	end
	-- Quests are the short loop: an active one, else one to take, beats the level-up.
	best = quested or take or best
	local run = config.dungeons[1]
	if not best and run and data.level >= run.level then
		best = { kind = "run", name = run.name, have = 0, need = 1 }
	end
	return { next = turnIn or best, long = Rules.longGoal(config, data) }
end

-- The longer goal: the lowest-level dungeon still locked, else max level, else the next
-- renown rank.
function Rules.longGoal(config: any, data: any): any?
	local dungeon
	for _, entry in config.dungeons do
		if entry.level > data.level and (not dungeon or entry.level < dungeon.level) then
			dungeon = entry
		end
	end
	if dungeon then
		return { kind = "dungeon", name = dungeon.name, have = data.level, need = dungeon.level }
	end
	local max = config.xp.maxLevel
	if data.level < max then
		return { kind = "maxLevel", have = data.level, need = max }
	end
	local rank, have, need = Rules.renown(config, data)
	return { kind = "renown", name = `rank {rank + 1}`, rank = rank + 1, have = have, need = need }
end

-- Rested XP (#295 offline reward): each hour offline banks `perHour` of the current level's
-- XP to next, up to `cap` levels' worth; kills pay double until the pool is spent.
Rules.RESTED = { perHour = 0.25, cap = 1.5 }

-- On join: banks the time offline since data.lastSeen (0 = never left). Returns the XP banked.
function Rules.rest(config: any, data: any, now: number): number
	local rested = config.rested or Rules.RESTED
	if data.lastSeen <= 0 or now <= data.lastSeen or data.level >= config.xp.maxLevel then
		return 0
	end
	local toNext = Rules.xpToNext(config, data.level)
	local hours = (now - data.lastSeen) / 3600
	local before = data.rested
	data.rested = math.min(
		math.floor(rested.cap * toNext),
		before + math.floor(hours * rested.perHour * toNext)
	)
	data.lastSeen = 0
	return data.rested - before
end

-- A kill's bonus XP from the rested pool: as much again as the kill, never more than is left.
function Rules.restedBonus(data: any, xp: number): number
	local bonus = math.min(xp, data.rested)
	data.rested -= bonus
	return bonus
end

-- v1 -> v2 added the rested pool and the time the player last left.
Rules.migrations = {
	[1] = function(data: any): any
		data.rested, data.lastSeen = data.rested or 0, data.lastSeen or 0
		return data
	end,
	-- v2 -> v3 added the drop pity counter (Gear.drop).
	[2] = function(data: any): any
		data.pity = data.pity or 0
		return data
	end,
}

-- Defaults for a new save.
-- Action product handlers for Monetization (#3): Receipts runs them with the save it records
-- the purchase in, so they are pure and never yield.
function Rules.actions(_config: any): { [string]: (any, any, any) -> boolean }
	local Dungeon = require("./Dungeon")
	return {
		revive = function(_, data)
			return Dungeon.grantRevive(data)
		end,
		key = function(_, data)
			return Dungeon.grantKey(data)
		end,
	}
end

function Rules.defaults(): { [string]: any }
	return {
		class = "", -- picked once
		level = 1,
		xp = 0,
		points = 0,
		spent = { strength = 0, defence = 0, speed = 0, mana = 0 },
		quests = { active = {}, done = {} }, -- active[id] = progress
		dungeons = {}, -- dungeons[id] = os.time() the next free run opens
		keys = 0,
		revives = 0,
		inventory = {}, -- gear: framework Inventory
		nextUid = 0,
		rested = 0, -- bonus XP banked offline (Rules.rest)
		lastSeen = 0, -- os.time() the player left; 0 while playing
		pity = 0, -- kills since the last gear drop (Gear.drop)
		daily = { day = -1, streak = 0 }, -- LiveOps streak, never claimed on a fresh save
	}
end

return Rules
