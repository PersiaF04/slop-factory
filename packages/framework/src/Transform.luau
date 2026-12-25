--!strict
-- Avatar transformations (#208 part 8), pure and server-side. A player earns tiers (by stat
-- total, raid boss losses or named milestones) and the server starts one on request: a
-- charge-up, then the form (a stat multiplier for `seconds`), then a cooldown. Clients send a
-- "transform" intent; unlocks, timing and multipliers come only from here and the server clock.

export type Tier = {
	id: string,
	name: string,
	multiplier: number,
	seconds: number, -- how long the form lasts
	cooldown: number, -- after the form ends, before any next transformation
	palette: { aura: string, hair: string, eyes: string }, -- hex colours
	aura: string, -- aura shape, e.g. "ember", "storm", "halo"
	unlock: { total: number?, bossLosses: number?, milestone: string? }, -- every one set must be met
}

export type Config = { charge: number, tiers: { Tier } }

export type State = {
	unlocked: { [string]: boolean },
	bossLosses: number,
	milestones: { [string]: boolean },
	tier: string?, -- the tier started last
	at: number, -- server time it started (0 = never)
}

local Transform = {}

function Transform.defaults(): State
	return { unlocked = {}, bossLosses = 0, milestones = {}, tier = nil, at = 0 }
end

local function find(config: Config, id: string?): Tier?
	for _, tier in config.tiers do
		if tier.id == id then
			return tier
		end
	end
	return nil
end

-- Unlocks every tier whose conditions are met by `total` and the saved progress; returns the
-- ids unlocked by this call (earlier unlocks are kept and not repeated).
function Transform.refresh(config: Config, state: State, total: number): { string }
	local fresh = {}
	for _, tier in config.tiers do
		local need = tier.unlock
		if
			not state.unlocked[tier.id]
			and total >= (need.total or 0)
			and state.bossLosses >= (need.bossLosses or 0)
			and (need.milestone == nil or state.milestones[need.milestone] == true)
		then
			state.unlocked[tier.id] = true
			table.insert(fresh, tier.id)
		end
	end
	return fresh
end

-- A raid boss beat this player: losing still counts towards some tiers.
function Transform.lose(config: Config, state: State, total: number): { string }
	state.bossLosses += 1
	return Transform.refresh(config, state, total)
end

function Transform.reach(config: Config, state: State, milestone: string, total: number): { string }
	state.milestones[milestone] = true
	return Transform.refresh(config, state, total)
end

-- "charge", "form", "cooldown" or "ready" at server time `now`, with the tier in play.
function Transform.phase(config: Config, state: State, now: number): (string, Tier?)
	for _, tier in config.tiers do
		if tier.id == state.tier then
			local formAt = state.at + config.charge
			if now < state.at then
				return "cooldown", tier -- a clock behind the start (another server) never restarts it
			elseif now < formAt then
				return "charge", tier
			elseif now < formAt + tier.seconds then
				return "form", tier
			elseif now < formAt + tier.seconds + tier.cooldown then
				return "cooldown", tier
			end
		end
	end
	return "ready", nil
end

-- Starts tier `id` if it is unlocked and nothing is charging, active or cooling down.
function Transform.start(config: Config, state: State, id: string, now: number): (boolean, string?)
	if not find(config, id) then
		return false, "unknown tier"
	elseif not state.unlocked[id] then
		return false, "locked"
	elseif Transform.phase(config, state, now) ~= "ready" then
		return false, "busy"
	end
	state.tier, state.at = id, now
	return true
end

-- Stat multiplier while in a form (1 while charging, cooling down or ready).
function Transform.multiplier(config: Config, state: State, now: number): number
	local phase, tier = Transform.phase(config, state, now)
	return if phase == "form" and tier then tier.multiplier else 1
end

-- Config problems, by path: 3+ tiers, unique ids, each stronger than the last, positive times.
function Transform.check(config: Config): { string }
	local errors, seen = {}, {}
	if #config.tiers < 3 then
		table.insert(errors, "tiers: needs at least 3")
	end
	if config.charge <= 0 then
		table.insert(errors, "charge: must be positive")
	end
	for i, tier in config.tiers do
		if seen[tier.id] then
			table.insert(errors, `tiers[{i}].id: duplicate {tier.id}`)
		end
		seen[tier.id] = true
		if tier.seconds <= 0 or tier.cooldown < 0 then
			table.insert(errors, `tiers[{i}]: seconds must be positive, cooldown not negative`)
		end
		local previous = config.tiers[i - 1]
		if previous and tier.multiplier <= previous.multiplier then
			table.insert(errors, `tiers[{i}].multiplier: must beat the tier before`)
		end
	end
	return errors
end

return Transform
