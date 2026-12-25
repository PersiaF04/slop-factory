--!strict
-- Scripted new player for the obby playtest (#295 part 8), through the real Rules at the modelled
-- first-timer's pace (Rules.pace: harder bands are slower, every hazard stage costs one fall).
-- At the top it records the lap and starts the next one (the server waits 5 s; one tick here).
local Bot = {}
Bot.TICK = 1

-- The harness passes framework modules `f` and the template `t`; the obby needs only its Rules.
function Bot.deps(_f: any, t: any): any
	return { rules = t.Rules }
end

function Bot.new(config: any, deps: any)
	local Rules = deps.rules
	local data, total = Rules.defaults(), #config.stages
	local spent, lap = 0, 0
	local self = { data = data }

	local function stageTime(): number
		return Rules.pace(config, data.stage)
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
			if Rules.hazard(config, data.stage) then
				Rules.died(data)
			end
			spent = 0
			local checkpoint = data.stage + 1
			Rules.reach(data, checkpoint, total)
			table.insert(events, "reward")
			local trail = Rules.trailAt(config, checkpoint)
			if trail and Rules.equip(config, data, trail.id) then
				table.insert(events, "wow")
				table.insert(events, "purchase") -- a trail unlock is the obby's upgrade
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
