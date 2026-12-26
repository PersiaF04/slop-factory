--!strict
-- Sky Journey (#852 lane E): one long free reward track. The actions quests count also earn
-- journey points; node k is reached at `threshold(k)` points and pays its reward once, claimed
-- in order, so the next prize is always in view. Pure rules over the save's `journey`
-- ({ points, claimed }, nil on older saves); the server calls them and pays the reward.
local SkyJourney = {}

-- A quest-shaped reward (framework Quests.Reward): a currency amount or boost minutes.
export type Reward = { currency: string?, amount: number?, boost: string?, minutes: number? }

export type Spec = {
	nodes: number,
	step: number,
	growth: number,
	points: { [string]: number },
	rewards: { Reward },
}
export type State = { points: number, claimed: number }

local function state(data: any): State
	data.journey = data.journey or { points = 0, claimed = 0 }
	return data.journey
end

-- Points needed to reach node k (0 for k = 0): the first gap is `step` and each next gap is
-- `growth` times the last, rounded to a whole number.
function SkyJourney.threshold(spec: Spec, k: number): number
	local total, gap = 0, spec.step
	for _ = 1, k do
		total += gap
		gap *= spec.growth
	end
	return math.floor(total + 0.5)
end

-- Node k's reward: the spec's rewards repeat along the track.
function SkyJourney.reward(spec: Spec, k: number): Reward
	return spec.rewards[(k - 1) % #spec.rewards + 1]
end

-- Adds the points `amount` of `kind` is worth (none for a kind the spec doesn't count, or a
-- non-positive amount) and returns them.
function SkyJourney.earn(spec: Spec, data: any, kind: string, amount: number): number
	local per = spec.points[kind]
	if not per or amount <= 0 then
		return 0
	end
	local journey = state(data)
	journey.points += per * amount
	return per * amount
end

-- For the HUD: the next node to claim (nil once all are), whether it is reached, and the
-- progress from the node before it (0 to 1).
function SkyJourney.next(spec: Spec, data: any): (number?, boolean, number)
	local journey = state(data)
	local k = journey.claimed + 1
	if k > spec.nodes then
		return nil, false, 1
	end
	local from, to = SkyJourney.threshold(spec, k - 1), SkyJourney.threshold(spec, k)
	return k, journey.points >= to, math.clamp((journey.points - from) / (to - from), 0, 1)
end

-- Claims the next node when it is reached: returns its number and reward, or nil and why.
function SkyJourney.claim(spec: Spec, data: any): (number?, Reward | string)
	local node, reached = SkyJourney.next(spec, data)
	if node == nil then
		return nil, "journey complete"
	end
	local k = node :: number -- refined above; the solver drops it across the early return
	if not reached then
		return nil, `node {k} not reached`
	end
	state(data).claimed = k
	return k, SkyJourney.reward(spec, k)
end

-- What is wrong with a `journey:` spec block (empty when it is fine): a known kind earns
-- points and every reward passes `rewardOk`. The factory passes Quests.KINDS and
-- Quests.rewardOk, so this module stays require-free.
function SkyJourney.validate(
	spec: any,
	kinds: { string },
	rewardOk: (Reward) -> boolean
): { string }
	local errors, earns = {}, false
	for kind, per in spec.points or {} do
		if not table.find(kinds, kind) then
			table.insert(errors, `points.{kind}: unknown kind`)
		elseif type(per) == "number" and per > 0 then
			earns = true
		end
	end
	if not earns then
		table.insert(errors, "points: no kind earns points")
	end
	for index, reward in spec.rewards or {} do
		if not rewardOk(reward) then
			table.insert(errors, `rewards[{index}]: a known currency amount or boost minutes`)
		end
	end
	return errors
end

return SkyJourney
