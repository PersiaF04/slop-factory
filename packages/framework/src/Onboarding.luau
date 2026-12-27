--!strict
-- First-minute onboarding, server side: highlight one action at a time, guarantee a reward
-- within `rewardSeconds`, show the next goal, then hand off to the core loop. Returning
-- players skip it. A saved step resumes a half-done flow (#1213), and the player may skip it.
-- Funnel events go through Analytics (docs/analytics.md).

export type Step = { id: string, hint: string }
export type Config = { steps: { Step }, nextGoal: string?, rewardSeconds: number? }
export type View = { hint: string?, goal: string?, done: boolean, step: string? }
export type Hooks = {
	analytics: any, -- Analytics.new(): uses custom and onboarding
	grant: (player: any) -> (), -- gives the guaranteed first reward (server-side)
	clock: (() -> number)?,
}

type State = { step: number, startedAt: number, rewarded: boolean, done: boolean }

local Onboarding = {}

Onboarding.REWARD_SECONDS = 30
Onboarding.HINT = "OnboardingHint" -- player attributes the client reads
Onboarding.GOAL = "OnboardingGoal"
Onboarding.STEP = "OnboardingStep" -- the highlighted step's id, for a client pointer (#1213)

function Onboarding.new(config: Config, hooks: Hooks)
	assert(#config.steps > 0, "onboarding needs at least one step")
	local now = hooks.clock or os.clock
	local within = config.rewardSeconds or Onboarding.REWARD_SECONDS
	local states: { [any]: State } = {}
	local self = {}

	-- `resume` is a saved progress() value: it wins over `returning`, so a half-done flow resumes.
	function self.start(player: any, returning: boolean, resume: number?)
		if resume then
			local step = math.clamp(math.floor(resume), 1, #config.steps + 2)
			local done = step > #config.steps
			states[player] =
				{ step = step, startedAt = now(), rewarded = returning or step > 1, done = done }
			return
		end
		local step = if returning then #config.steps + 2 else 1 -- returning: saved as skipped
		states[player] = { step = step, startedAt = now(), rewarded = returning, done = returning }
		if returning then
			hooks.analytics.custom(player, "OnboardingSkipped", 1)
		end
	end

	-- The player got a reward on their own: no guaranteed reward is needed.
	function self.rewarded(player: any)
		local s = states[player]
		if s then
			s.rewarded = true
		end
	end

	-- Grants the guaranteed reward once, when the window has passed with none. Call each second.
	function self.tick(player: any)
		local s = states[player]
		if s and not s.rewarded and now() - s.startedAt >= within then
			s.rewarded = true
			hooks.grant(player)
			hooks.analytics.onboarding(player, "FirstCollect") -- logs TimeToFirstReward
		end
	end

	-- The player did `id`; advances only if it is the highlighted step.
	function self.did(player: any, id: string)
		local s = states[player]
		if not s or s.done or config.steps[s.step].id ~= id then
			return
		end
		hooks.analytics.custom(player, "OnboardingStep", s.step)
		s.step += 1
		if s.step > #config.steps then
			s.done = true
			hooks.analytics.custom(player, "OnboardingDone", now() - s.startedAt)
		end
	end

	-- The player chose to skip the rest: no hint and no next goal from here on.
	function self.skip(player: any)
		local s = states[player]
		if s and not s.done then
			hooks.analytics.custom(player, "OnboardingSkipButton", s.step)
			s.done, s.step = true, #config.steps + 2
		end
	end

	-- The step to save and pass back as `resume`: 1.. while running, past #steps once finished
	-- or skipped (#steps + 2 when skipped or returning, so no next goal); nil if not started.
	function self.progress(player: any): number?
		local s = states[player]
		return s and s.step
	end

	-- What the client shows: the highlighted step's hint, then the next goal when it is finished (not when skipped).
	function self.view(player: any): View
		local s = states[player]
		if not s or s.done then
			return {
				hint = nil,
				goal = if s and s.step == #config.steps + 1 then config.nextGoal else nil,
				done = true,
			}
		end
		local step = config.steps[s.step]
		return { hint = step.hint, goal = nil, done = false, step = step.id }
	end

	-- Replicates the view to the client as player attributes, which OnboardingHint shows.
	function self.publish(player: any)
		local view = self.view(player)
		player:SetAttribute(Onboarding.HINT, view.hint)
		player:SetAttribute(Onboarding.GOAL, view.goal)
		player:SetAttribute(Onboarding.STEP, view.step)
	end

	-- Logs the last step completed if the player leaves mid-onboarding, then forgets them.
	function self.left(player: any)
		local s = states[player]
		if s and not s.done then
			hooks.analytics.custom(player, "OnboardingDropOff", s.step - 1)
		end
		states[player] = nil
	end

	return self
end

return Onboarding
