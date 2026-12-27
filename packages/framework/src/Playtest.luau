--!strict
-- Scripted new-player playtest (#295 part 2): plays a template's bot on a virtual clock and
-- records time to first reward, to first purchase or upgrade (#686) and to first "wow" (rare
-- drop, big upgrade), how long the HUD showed no next goal reachable within the bar, and how often a funny fail (the comedy
-- block's fails, a "funny" event) happened in play. Pure: no engine services, no real time.
local Playtest = {}

-- The #295 bar, in seconds. Never loosen it to make a template pass.
Playtest.BAR = { firstReward = 30, firstPurchase = 30, firstWow = 180, nextGoal = 120 }
-- R01 (engagement report): first reward within 10 s, reported as its own measured line.
Playtest.R01 = 10
-- Onboarding bar (#1563): first reward <= 10 s, first hatch <= 60 s, first zone <= 5 min.
Playtest.ONBOARDING = table.freeze({ firstReward = 10, firstHatch = 60, firstZone = 300 })

-- `next`: seconds until the next goal is reached at the current pace; `long`: the longer goal.
export type Goals = { next: number?, long: string? }
export type Bot = {
	step: (self: any, now: number) -> { string }, -- one tick: "reward", "purchase", "wow", "funny", "hatch", "zone"
	goals: (self: any) -> Goals,
}
export type Metrics = {
	firstReward: number?,
	firstPurchase: number?, -- a purchase or an upgrade
	firstWow: number?,
	firstHatch: number?,
	firstZone: number?,
	blindSeconds: number,
	fails: number,
}

function Playtest.run(bot: Bot, seconds: number, tick: number): Metrics
	local metrics: Metrics = { blindSeconds = 0, fails = 0 }
	for i = 1, math.floor(seconds / tick + 0.5) do
		local now = i * tick
		for _, event in bot:step(now) do
			if event == "reward" and not metrics.firstReward then
				metrics.firstReward = now
			elseif event == "purchase" and not metrics.firstPurchase then
				metrics.firstPurchase = now
			elseif event == "wow" and not metrics.firstWow then
				metrics.firstWow = now
			elseif event == "hatch" and not metrics.firstHatch then
				metrics.firstHatch = now
			elseif event == "zone" and not metrics.firstZone then
				metrics.firstZone = now
			elseif event == "funny" then
				metrics.fails += 1
			end
		end
		local goals = bot:goals()
		if not goals.long or not goals.next or goals.next > Playtest.BAR.nextGoal then
			metrics.blindSeconds += tick
		end
	end
	return metrics
end

local function within(failures: { string }, name: string, at: number?, bar: number)
	if not at or at > bar then
		local seen = if at then `at {math.ceil(at)} s` else "never"
		table.insert(failures, `{name} {seen} (bar {bar} s)`)
	end
end

-- Failures against the bar, one line each; empty when the playtest passes.
function Playtest.check(metrics: Metrics): { string }
	local failures = {}
	within(failures, "first reward", metrics.firstReward, Playtest.BAR.firstReward)
	within(failures, "first purchase or upgrade", metrics.firstPurchase, Playtest.BAR.firstPurchase)
	within(failures, "first wow", metrics.firstWow, Playtest.BAR.firstWow)
	if metrics.blindSeconds > 0 then
		local blind = math.ceil(metrics.blindSeconds)
		table.insert(failures, `no next goal within {Playtest.BAR.nextGoal} s for {blind} s`)
	end
	return failures
end

-- Onboarding bar (#1563): first reward <= 10 s, first hatch <= 60 s, first zone <= 300 s,
-- and returning players skip the tour. Empty when all four pass.
function Playtest.checkOnboarding(metrics: Metrics, tourSkippedOnReturn: boolean): { string }
	local failures, bar = {}, Playtest.ONBOARDING
	within(failures, "first reward", metrics.firstReward, bar.firstReward)
	within(failures, "first hatch", metrics.firstHatch, bar.firstHatch)
	within(failures, "first zone", metrics.firstZone, bar.firstZone)
	if not tourSkippedOnReturn then
		table.insert(failures, "tour not skipped on return")
	end
	return failures
end

-- The R01 measured line: when the first reward came against its 10 s bar.
function Playtest.r01(metrics: Metrics): string
	local at = metrics.firstReward
	local seen = if at then `at {math.ceil(at)} s` else "never"
	local verdict = if at and at <= Playtest.R01 then "met" else "over"
	return `R01 first reward {seen} (bar {Playtest.R01} s): {verdict}`
end

return Playtest
