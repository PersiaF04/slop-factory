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
-- the levels gained. XP stops counting at maxLevel.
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
	data.xp = if data.level >= config.xp.maxLevel then 0 else data.xp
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

-- Derived combat numbers for the character.
function Rules.derived(config: any, data: any, gear: { number }?): { [string]: number }
	local stats, scaling = Rules.stats(config, data, gear), config.scaling
	local attack = if class(config, data.class).style == "magic" then stats.mana else stats.strength
	local walk = scaling.walkSpeed
	return {
		maxHealth = scaling.health.base
			+ scaling.health.perLevel * (data.level - 1)
			+ scaling.health.perDefence * stats.defence,
		power = 1 + scaling.power * attack,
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

-- Defaults for a new save.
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
	}
end

return Rules
