-- Rpg genre model for the economy simulator. The sim's currency is XP: kills on the best enemy
-- in an open zone pay it, a level costs the XP still missing, a quest or dungeon run costs the
-- XP the time spent on it could have ground (and pays its own XP back), and a run's chest equips
-- the next missing chest gear in its slot. The greedy player plays the first class and puts every point in
-- its attack stat; past max level XP buys renown ranks (more power), so every goal stays.
-- Uses the template's own Rules and Combat; kill drops and rested XP are left out (conservative).
local Combat = require("../../../templates/rpg/src/shared/Combat")
local Dungeon = require("../../../templates/rpg/src/shared/Dungeon")
local Rules = require("../../../templates/rpg/src/shared/Rules")

local Model = {}

Model.RESPAWN = 3 -- seconds from one kill to the next target
Model.WALK = 15 -- seconds per pickup or delivery a quest asks for

local function find(list: { any }, id: string): any
	for _, entry in list do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

function Model.start(config: any, _player: any): any
	local data = Rules.defaults()
	Rules.pickClass(config, data, config.classes[1].id)
	return { config = config, balance = 0, data = data, now = 0, gear = {}, owned = {} }
end

local function attackStat(state: any): string
	return if find(state.config.classes, state.data.class).style == "magic"
		then "mana"
		else "strength"
end

local function grant(state: any, xp: number)
	Rules.addXp(state.config, state.data, math.floor(xp))
	Rules.spend(state.data, attackStat(state), state.data.points)
end

-- Seconds to kill one enemy with the class ability, equipped gear included.
local function killTime(state: any, enemy: any): number
	local config, data = state.config, state.data
	local bonus = { 0, 0, 0, 0 }
	for _, item in state.gear do
		for i, value in item.stats do
			bonus[i] += value
		end
	end
	local ability
	for _, entry in config.abilities do
		ability = if entry.class == data.class then entry else ability
	end
	local hit = Combat.damage(ability, Rules.derived(config, data, bonus).power, 0)
	return math.ceil(enemy.health / hit) * ability.cooldown
end

-- XP per second on the best enemy in an open zone (dungeon bosses live in their arenas).
function Model.income(state: any): number
	local best = 0
	for _, zone in state.config.zones do
		if state.data.level >= zone.level then
			for _, id in zone.enemies do
				local enemy = find(state.config.enemies, id)
				best = math.max(best, enemy.xp / (killTime(state, enemy) + Model.RESPAWN))
			end
		end
	end
	return best
end

local function missingChestGear(state: any, dungeon: any): { any }
	local out = {}
	for _, item in Dungeon.chestSpec(state.config, dungeon).collectibles do
		if not state.owned[item.id] then
			table.insert(out, item)
		end
	end
	return out
end

function Model.goals(state: any): { any }
	local config, data, goals = state.config, state.data, {}
	local rate = Model.income(state)
	local function add(name: string, seconds: number, buy: (number) -> ())
		table.insert(goals, {
			name = name,
			cost = seconds * rate,
			buy = function(s: any, t: number)
				s.now = t or s.now
				buy(s.now)
			end,
		})
	end
	-- The next level, or past max level the next renown rank.
	local rank, have, need = Rules.renown(config, data)
	local capped = data.level >= config.xp.maxLevel
	local missingXp = if capped then need - have else Rules.xpToNext(config, data.level) - data.xp
	table.insert(goals, {
		name = if capped then `renown {rank + 1}` else `level {data.level + 1}`,
		cost = missingXp,
		buy = function(s: any, t: number)
			s.now = t or s.now
			grant(s, missingXp)
		end,
	})
	for _, quest in config.quests do
		if data.level >= quest.level and not data.quests.done[quest.id] then
			local enemy = quest.kind == "kill" and find(config.enemies, quest.target)
			local seconds = quest.count
				* (if enemy then killTime(state, enemy) + Model.RESPAWN else Model.WALK)
			add(`quest {quest.id}`, seconds, function()
				data.quests.done[quest.id] = if quest.repeatable then nil else true
				grant(state, quest.xp + (if enemy then quest.count * enemy.xp else 0))
			end)
		end
	end
	for _, dungeon in config.dungeons do
		local missing = missingChestGear(state, dungeon)
		if data.level >= dungeon.level then
			local boss = find(config.enemies, dungeon.boss)
			local wait = math.max(0, (data.dungeons[dungeon.id] or 0) - state.now)
			add(`run {dungeon.id}`, wait + killTime(state, boss), function(now)
				data.dungeons[dungeon.id] = now + dungeon.cooldown
				for i = 1, math.min(dungeon.chest.rolls, #missing) do
					state.owned[missing[i].id], state.gear[missing[i].slot] = true, missing[i]
				end
				grant(state, boss.xp)
			end)
		end
	end
	return goals
end

return Model
