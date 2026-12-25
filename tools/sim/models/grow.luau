-- Grow genre model for the economy simulator. A bed planted with a seed earns that crop's expected
-- sale (mutations at the average weather boost, the set bonus once its index set is found) less
-- the seed, per grow; the shop's restock caps how many beds each seed can keep busy. Goals: plant
-- an empty bed, replant a bed with a better seed, the next plot expansion, then compost levels.
-- Uses the template's own Rules so the sim and the game cannot drift apart. Onboarding plants
-- the first seed.
local Rules = require("../../../templates/grow/src/shared/Rules")

local Model = {}

-- Mean weather boost on mutation chances over one full cycle of events.
local function meanBoost(config: any): number
	local weather, total = config.weather, 0
	local span = weather.every * #weather.events
	for t = 0, span - 1 do
		local event = Rules.weather(config, t)
		total += if event then event.boost else 1
	end
	return total / span
end

-- Expected coins per second from one bed of `seed`, net of the seed's price.
local function perBed(state: any, seed: any): number
	local config, boost = state.config, state.boost
	local plain, value = 1, 0
	for _, mutation in config.mutations do
		local chance = math.min(1, mutation.chance * boost)
		plain -= chance
		local crop = { seed = seed.id, mutation = mutation.id }
		value += chance * Rules.value(config, crop, state.data)
	end
	value += math.max(0, plain) * Rules.value(config, { seed = seed.id }, state.data)
	return (value - seed.cost) / seed.growSeconds
end

-- How many beds a seed can keep planted from the shop's restocks, and how many of its are busy.
local function cap(config: any, seed: any): number
	return seed.stock * seed.growSeconds / config.restockSeconds
end

local function busy(config: any, seed: any, have: { [string]: number }): number
	return math.min(have[seed.id] or 0, cap(config, seed))
end

local function counts(state: any): { [string]: number }
	local out = {}
	for _, id in state.beds do
		out[id] = (out[id] or 0) + 1
	end
	return out
end

function Model.start(config: any, _player: any): any
	local data = Rules.defaults(config)
	local state = { config = config, data = data, balance = 0, beds = {}, grown = {}, t = 0 }
	state.boost = meanBoost(config)
	state.beds[1] = config.seeds[1].id
	return state
end

function Model.income(state: any): number
	local total, have = 0, counts(state)
	for _, seed in state.config.seeds do
		total += perBed(state, seed) * busy(state.config, seed, have)
	end
	return total
end

-- Counts the harvests since the last goal; a seed's index set is found once each variant's
-- expected count reaches one (plain on the first harvest).
local function harvest(state: any, now: number)
	local config, have = state.config, counts(state)
	for _, seed in config.seeds do
		local grown = (state.grown[seed.id] or 0)
			+ busy(config, seed, have) * (now - state.t) / seed.growSeconds
		state.grown[seed.id] = grown
		for _, mutation in config.mutations do
			if grown * math.min(1, mutation.chance * state.boost) >= 1 then
				state.data.index[Rules.variant(seed.id, mutation.id)] = true
			end
		end
		if grown >= 1 then
			state.data.index[Rules.variant(seed.id)] = true
		end
	end
	state.t = now
end

local function goal(goals: { any }, name: string, cost: number, apply: (any) -> ())
	table.insert(goals, {
		name = name,
		cost = cost,
		buy = function(s, now)
			harvest(s, now)
			apply(s)
		end,
	})
end

function Model.goals(state: any): { any }
	local config, data, goals, have = state.config, state.data, {}, counts(state)
	local slots = Rules.slots(config, data)
	for _, seed in config.seeds do
		if (have[seed.id] or 0) < cap(config, seed) then
			local gain = perBed(state, seed)
			local bed, worst = nil, gain
			for i = 1, slots do
				local current = state.beds[i] and Rules.seed(config, state.beds[i])
				local earns = if current then perBed(state, current) else -math.huge
				if earns < worst then
					bed, worst = i, earns
				end
			end
			if bed then
				local verb = if state.beds[bed] then "replant" else "plant"
				goal(goals, `{verb} {seed.id}`, seed.cost, function(s)
					s.beds[bed] = seed.id
				end)
			end
		end
	end
	local expansion = Rules.expansionCost(config, data)
	if expansion then
		local name = `expand {data.extraSlots // config.expansion.slots + 1}`
		goal(goals, name, expansion, function(s)
			s.data.extraSlots += config.expansion.slots
		end)
	end
	local compost = Rules.compostCost(config, data)
	if compost then
		goal(goals, `compost {(data.compost or 0) + 1}`, compost, function(s)
			s.data.compost = (s.data.compost or 0) + 1
		end)
	end
	return goals
end

return Model
