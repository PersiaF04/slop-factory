--!strict
-- First-minute onboarding, server side: highlight one action at a time, guarantee a reward
-- within `rewardSeconds`, show the next goal, then hand off to the core loop. Returning
-- players skip it. Funnel events go through Analytics (docs/analytics.md).

export type Step = { id: string, hint: string }
export type Config = { steps: { Step }, nextGoal: string, rewardSeconds: number? }
export type View = { hint: string?, goal: string?, done: boolean }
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

function Onboarding.new(config: Config, hooks: Hooks)
	assert(#config.steps > 0, "onboarding needs at least one step")
	local now = hooks.clock or os.clock
	local within = config.rewardSeconds or Onboarding.REWARD_SECONDS
	local states: { [any]: State } = {}
	local self = {}

	function self.start(player: any, returning: boolean)
		states[player] = { step = 1, startedAt = now(), rewarded = returning, done = returning }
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

	-- What the client shows: the highlighted step's hint, then the next goal when it is finished (not when skipped).
	function self.view(player: any): View
		local s = states[player]
		if not s or s.done then
			return {
				hint = nil,
				goal = if s and s.step > #config.steps then config.nextGoal else nil,
				done = true,
			}
		end
		return { hint = config.steps[s.step].hint, goal = nil, done = false }
	end

	-- Replicates the view to the client as player attributes, which OnboardingHint shows.
	function self.publish(player: any)
		local view = self.view(player)
		player:SetAttribute(Onboarding.HINT, view.hint)
		player:SetAttribute(Onboarding.GOAL, view.goal)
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
