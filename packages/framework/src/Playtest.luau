--!strict
-- Scripted new-player playtest (#295 part 2): plays a template's bot on a virtual clock and
-- records time to first reward, time to first "wow" (rare drop, big upgrade) and how long the
-- HUD showed no next goal reachable within the bar. It also notes when the player first saw a
-- funny fail (the comedy block's, e.g. a jammed pad). Pure: no engine services, no real time.
local Playtest = {}

-- The #295 bar, in seconds. Never loosen it to make a template pass.
Playtest.BAR = { firstReward = 30, firstWow = 180, nextGoal = 120 }

-- `next`: seconds until the next goal is reached at the current pace; `long`: the longer goal.
export type Goals = { next: number?, long: string? }
export type Bot = {
	step: (self: any, now: number) -> { string }, -- one tick of play; events "reward", "wow", "funny"
	goals: (self: any) -> Goals,
}
export type Metrics = {
	firstReward: number?,
	firstWow: number?,
	firstFunny: number?,
	blindSeconds: number,
}

function Playtest.run(bot: Bot, seconds: number, tick: number): Metrics
	local metrics: Metrics = { blindSeconds = 0 }
	for i = 1, math.floor(seconds / tick + 0.5) do
		local now = i * tick
		for _, event in bot:step(now) do
			if event == "reward" and not metrics.firstReward then
				metrics.firstReward = now
			elseif event == "wow" and not metrics.firstWow then
				metrics.firstWow = now
			elseif event == "funny" and not metrics.firstFunny then
				metrics.firstFunny = now
			end
		end
		local goals = bot:goals()
		if not goals.long or not goals.next or goals.next > Playtest.BAR.nextGoal then
			metrics.blindSeconds += tick
		end
	end
	return metrics
end

-- Failures against the bar, one line each; empty when the playtest passes.
function Playtest.check(metrics: Metrics): { string }
	local failures = {}
	local function within(name: string, at: number?, bar: number)
		if not at or at > bar then
			local seen = if at then `at {math.ceil(at)} s` else "never"
			table.insert(failures, `{name} {seen} (bar {bar} s)`)
		end
	end
	within("first reward", metrics.firstReward, Playtest.BAR.firstReward)
	within("first wow", metrics.firstWow, Playtest.BAR.firstWow)
	if metrics.blindSeconds > 0 then
		local blind = math.ceil(metrics.blindSeconds)
		table.insert(failures, `no next goal within {Playtest.BAR.nextGoal} s for {blind} s`)
	end
	return failures
end

return Playtest
