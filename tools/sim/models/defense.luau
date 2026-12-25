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
	local won = { wave = config.match.waves, result = "won", difficulty = difficulty }
	return {
		config = config,
		balance = 0,
		data = Meta.defaults(config),
		coinsPerSecond = Meta.reward(config, won) / seconds,
		gemsPerSecond = Meta.summonReward(config, won) / seconds,
		gems = 0,
	}
end

function Model.income(state: any): number
	return state.coinsPerSecond
end

-- Level-ups (Coins) for every owned unit below max; a summon (paid in summon currency earned
-- from wins, converted at the wait it needs) while a unit is still missing.
function Model.goals(state: any): { any }
	local config, data, goals = state.config, state.data, {}
	for id, level in data.units do
		if level < config.levels.max then
			table.insert(goals, {
				name = `level {id} to {level + 1}`,
				cost = Meta.levelCost(config, level),
				buy = function(s)
					s.data.units[id] += 1
				end,
			})
		end
	end
	for _, unit in config.collection.collectibles do
		if not data.units[unit.id] and state.gemsPerSecond > 0 then
			-- Summon currency is its own balance: cost the summon as the Coins a player earns
			-- while waiting for it (conservative: those Coins go unspent in the model).
			local gemWait = config.summon.cost / state.gemsPerSecond
			table.insert(goals, {
				name = `summon {unit.id}`,
				cost = gemWait * state.coinsPerSecond,
				buy = function(s)
					s.data.units[unit.id] = 1
				end,
			})
			break
		end
	end
	return goals
end

return Model
