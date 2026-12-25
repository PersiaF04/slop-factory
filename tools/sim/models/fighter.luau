-- Fighter genre model for the economy simulator. The sim's currency is training points: a
-- milestone (technique, rank, tier, ascension) costs the points still missing, a raid clear
-- costs the points the fight time could have trained, and gear is bought once raid coins cover
-- it. The greedy player trains every stat evenly. Uses the template's own Rules.
local Rules = require("../../../templates/fighter/src/shared/Rules")

local Model = {}

function Model.start(config: any, player: any): any
	local data = Rules.defaults(config)
	data.gear, data.ascensions = 0, 0
	return { config = config, player = player, balance = 0, data = data }
end

local function taps(state: any): number
	return math.min(state.player.clicksPerSecond, 1 / state.config.train.cooldown)
end

-- Training points per second: taps times gain, gear and ascension (no passes or events).
function Model.income(state: any): number
	local config, data = state.config, state.data
	return taps(state)
		* config.train.gain
		* Rules.gearMultiplier(config, data)
		* Rules.ascendMultiplier(config, data)
end

local function spread(state: any, total: number)
	for _, stat in state.config.stats do
		state.data.stats[stat] = total / #state.config.stats
	end
end

function Model.goals(state: any): { any }
	local config, data = state.config, state.data
	local total, goals = Rules.total(config, data), {}
	local function milestone(name: string, need: number)
		if need > total then
			table.insert(goals, {
				name = name,
				cost = need - total,
				buy = function()
					spread(state, need)
				end,
			})
		end
	end
	for _, technique in config.techniques do
		milestone(technique.id, technique.requires * #config.stats)
	end
	for _, rank in config.ranks do
		milestone(`rank {rank.id}`, rank.total)
	end
	local need = Rules.ascendNeed(config, data)
	table.insert(goals, {
		name = `rebirth {data.ascensions + 1}`,
		cost = math.max(0, need - total),
		rebirth = true,
		buy = function()
			spread(state, need)
			Rules.ascend(config, data)
		end,
	})
	-- A solo raid clear at the best unlocked technique's damage, plus the respawn wait.
	local damage = 0
	for _, technique in Rules.techniques(config, data) do
		damage = math.max(damage, technique.damage)
	end
	local piece = config.gear[data.gear + 1]
	if damage > 0 and piece then
		local boss = config.raids[1]
		local seconds = boss.health / (damage / math.max(config.attack.cooldown, 1 / taps(state)))
		table.insert(goals, {
			name = `raid {boss.id}`,
			cost = (seconds + 10) * Model.income(state),
			buy = function()
				data.currencies[config.coins] += boss.reward
			end,
		})
	end
	if piece and data.currencies[config.coins] >= piece.cost then
		table.insert(goals, {
			name = `gear {piece.id}`,
			cost = 0,
			buy = function()
				data.currencies[config.coins] -= piece.cost
				data.gear += 1
			end,
		})
	end
	return goals
end

return Model
