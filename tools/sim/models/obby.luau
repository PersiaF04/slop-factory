-- Obby genre model for the economy simulator. The obby's currency is climbing time: income is one
-- second of play per second, and each goal is an unlock priced in the seconds of climbing it takes
-- at the modelled first-timer's pace (Rules.pace): the next trail, then a new lap (a time to beat)
-- once every trail is worn. A trail more than the dead-zone limit up the tower fails the curve.
local Rules = require("../../../templates/obby/src/shared/Rules")

local Model = {}

local TOP = 5 -- seconds at the finish before the next lap starts (the server's pause)

-- Climbing seconds from checkpoint `from` to checkpoint `to`.
local function climb(config: any, from: number, to: number): number
	local seconds = 0
	for stage = from, to - 1 do
		seconds += Rules.pace(config, stage)
	end
	return seconds
end

function Model.start(config: any, _player: any): any
	return { config = config, balance = 0, at = 1, trails = 0, laps = 0 }
end

function Model.income(_state: any): number
	return 1
end

function Model.goals(state: any): { any }
	local config, finish = state.config, #state.config.stages + 1
	local trail = config.trails[state.trails + 1]
	if trail then
		return {
			{
				name = `trail {trail.id}`,
				cost = climb(config, state.at, trail.stage),
				buy = function(s)
					s.trails += 1
					s.at = trail.stage
				end,
			},
		}
	end
	return {
		{
			name = `lap {state.laps + 1}`,
			cost = climb(config, state.at, finish) + TOP,
			buy = function(s)
				s.laps += 1
				s.at = 1
			end,
		},
	}
end

return Model
