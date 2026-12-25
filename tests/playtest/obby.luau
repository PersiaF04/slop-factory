--!strict
-- Scripted new player for the obby playtest (#295 part 8), through the real Rules: a stage takes
-- PACE seconds plus HARDER for each difficulty band above the first, and every hazard stage costs
-- one fall (FALL seconds back from the checkpoint). A first-timer's pace, not a speedrunner's.
-- At the top it records the lap and starts the next one (the server waits 5 s; one tick here).
local Bot = {}
Bot.TICK = 1
Bot.PACE, Bot.HARDER, Bot.FALL = 8, 5, 6

-- The harness passes framework modules `f` and the template `t`; the obby needs only its Rules.
function Bot.deps(_f: any, t: any): any
	return { rules = t.Rules }
end

function Bot.new(config: any, deps: any)
	local Rules = deps.rules
	local data, total = Rules.defaults(), #config.stages
	local spent, lap = 0, 0
	local self = { data = data }

	local function hazard(stage: number): boolean
		for _, part in Rules.MODULES[config.stages[stage]] do
			if part.kill then
				return true
			end
		end
		return false
	end

	local function stageTime(): number
		local stage = data.stage
		local seconds = Bot.PACE + Bot.HARDER * (Rules.band(stage, total) - 1)
		return seconds + (if hazard(stage) then Bot.FALL else 0)
	end

	function self.step(_, _now: number): { string }
		local events = {}
		if data.stage > total then
			Rules.lap(data)
			spent, lap = 0, 0
			return events
		end
		spent += Bot.TICK
		lap += Bot.TICK
		if spent >= stageTime() then
			if hazard(data.stage) then
				Rules.died(data)
			end
			spent = 0
			local checkpoint = data.stage + 1
			Rules.reach(data, checkpoint, total)
			table.insert(events, "reward")
			local trail = Rules.trailAt(config, checkpoint)
			if trail and Rules.equip(config, data, trail.id) then
				table.insert(events, "wow")
			end
			if checkpoint > total then
				Rules.finish(data, lap, true)
			end
		end
		return events
	end

	-- Seconds to the next checkpoint at this pace, and the HUD's longer goal.
	function self.goals(_): { next: number?, long: string? }
		local next = if data.stage > total then Bot.TICK else stageTime() - spent
		return { next = next, long = Rules.goals(config, data).long }
	end

	return self
end

return Bot
