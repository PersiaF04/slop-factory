-- Tycoon genre model for the economy simulator: build the cheapest button on show as soon as it is
-- affordable, then rebirth once the base is done, which tears it down for a compounding bonus.
-- Uses the template's own Rules so the sim and the game cannot drift apart. The collector is
-- banked at once (as with Auto Collect), so walking to it is not modelled.
local Rebirth = require("../../../packages/framework/src/Rebirth")
local Rules = require("../../../templates/tycoon/src/shared/Rules")

local Model = {}

-- Free buttons (the starter dropper) are built on the first step, at the start and after a rebirth.
local function buildFree(config: any, data: any)
	for _, button in config.buttons do
		if button.cost == 0 and Rules.available(config, data, button.id) then
			data.built[button.id] = true
		end
	end
end

function Model.start(config: any, _player: any): any
	local data = Rules.defaults(config)
	buildFree(config, data)
	return { config = config, data = data, balance = 0 }
end

function Model.income(state: any): number
	return Rules.perSecond(state.config, state.data) * Rules.multiplier(state.config, state.data, 0)
end

function Model.goals(state: any): { any }
	local config, data, goals = state.config, state.data, {}
	for _, button in config.buttons do
		if Rules.available(config, data, button.id) then
			table.insert(goals, {
				name = button.id,
				cost = button.cost,
				buy = function(s)
					s.data.built[button.id] = true
				end,
			})
		end
	end
	if #goals == 0 then
		table.insert(goals, {
			name = `rebirth {data.rebirths + 1}`,
			cost = Rebirth.cost(config.rebirth, data.rebirths),
			rebirth = true,
			buy = function(s)
				s.data.rebirths += 1
				Rules.teardown(s.data)
				buildFree(s.config, s.data)
				s.balance = 0
			end,
		})
	end
	return goals
end

return Model
