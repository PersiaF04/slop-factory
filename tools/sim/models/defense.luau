-- Tower defence genre model for the economy simulator: win middle-difficulty matches back to back for
-- Coins (and summon currency), summon a new unit whenever a summon is affordable and units are
-- missing, and level the loadout's units with Coins. Uses the template's own Rules and Meta.
local Meta = require("../../../templates/defense/src/shared/Meta")
local Rules = require("../../../templates/defense/src/shared/Rules")

local Model = {}

local BETWEEN_WAVES = 5 -- seconds a player takes to tap Next wave

-- Seconds a won match takes: each wave lasts until its last enemy has walked the whole path
-- (the slowest case; good defences end it sooner), plus the pause before the next wave.
function Model.matchSeconds(config: any, difficulty: string): number
	local length, total = Rules.pathLength(config.map.path), 0
	for n = 1, config.match.waves do
		local last = 0
		for _, spawn in Rules.wave(config, n, difficulty) do
			last = math.max(last, spawn.at + length / spawn.speed)
		end
		total += last + BETWEEN_WAVES
	end
	return total
end

function Model.start(config: any, _player: any): any
	local difficulty = config.difficulties[math.ceil(#config.difficulties / 2)].id
	local seconds = Model.matchSeconds(config, difficulty)
	local bounty = 0
	for n = 1, config.match.waves do
		for _, spawn in Rules.wave(config, n, difficulty) do
			bounty += spawn.reward
		end
	end
	local won =
		{ wave = config.match.waves, result = "won", difficulty = difficulty, bounty = bounty }
	return {
		config = config,
		balance = 0,
		data = Meta.defaults(config),
		coinsPerSecond = Meta.reward(config, won) / seconds,
		gemsPerSecond = Meta.summonReward(config, won) / seconds,
		now = 0, -- seconds played at the last purchase (the engine passes it to buy)
		gemsSpent = 0,
	}
end

function Model.income(state: any): number
	return state.coinsPerSecond * Meta.coinBonus(state.config, state.data)
end

-- Level-ups (Coins) for every owned unit below max, and a free (Coins) summon once the summon
-- currency wins pay alongside has piled up while a unit is still missing; with nothing else to
-- buy, the summon costs the Coins earned while waiting for it.
function Model.goals(state: any): { any }
	local config, data, goals = state.config, state.data, {}
	for id, level in data.units do
		if level == config.levels.max and config.levels.ascend then
			table.insert(goals, {
				name = `rebirth: ascend {id}`,
				cost = Meta.ascendCost(config),
				rebirth = true,
				buy = function(s, now)
					s.data.units[id], s.now = 1, now
					s.data.ascended[id] = (s.data.ascended[id] or 0) + 1
				end,
			})
		elseif level < config.levels.max then
			table.insert(goals, {
				name = `level {id} to {level + 1}`,
				cost = Meta.levelCost(config, level),
				buy = function(s, now)
					s.data.units[id] += 1
					s.now = now
				end,
			})
		end
	end
	for _, unit in config.collection.collectibles do
		local gems = state.gemsPerSecond * state.now - state.gemsSpent
		local short = config.summon.cost - gems
		if not data.units[unit.id] and state.gemsPerSecond > 0 and (short <= 0 or #goals == 0) then
			table.insert(goals, {
				name = `summon {unit.id}`,
				cost = math.max(short, 0) / state.gemsPerSecond * state.coinsPerSecond,
				buy = function(s, now)
					s.data.units[unit.id], s.now = 1, now
					s.gemsSpent += config.summon.cost
				end,
			})
			break
		end
	end
	return goals
end

return Model
