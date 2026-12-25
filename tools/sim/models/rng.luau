-- Rng genre model for the economy simulator. Rolls are the only income (one per roll.seconds,
-- at base luck: no potions or passes), so `balance` is the total rolls made, never spent. The
-- goals are the HUD's (Rules.goals): each unfound wisp at the roll count where it is expected
-- (one in N for its rarity, times the wisps sharing it), the next pity-tier-or-rarer pull
-- (expected within the pity window), and each index lap (every wisp rolled n times, n doubling).
-- Uses the template's own Rules so the two cannot drift apart.
local Rules = require("../../../templates/rng/src/shared/Rules")

local Model = {}

function Model.start(config: any, _player: any): any
	return { config = config, found = {}, lap = 1, balance = 0 }
end

function Model.income(state: any): number
	return 1 / state.config.roll.seconds
end

-- Expected rolls to roll one particular wisp, and to pull the pity rarity or rarer.
local function expected(config: any, item: any): number
	local share = 0
	for _, other in config.collection.collectibles do
		share += if other.rarity == item.rarity then 1 else 0
	end
	return share / Rules.chance(config.collection.rarities, item.rarity)
end
local function pityPull(config: any): number
	local floor, p = Rules.rank(config, config.pity.rarity), 0
	for _, rarity in config.collection.rarities do
		if Rules.rank(config, rarity.name) >= floor then
			p += Rules.chance(config.collection.rarities, rarity.name)
		end
	end
	return math.min(config.pity.after, 1 / p)
end

-- A goal reached when the total rolls hit `at`; balance is kept (a roll is not spent).
local function goal(name: string, at: number, apply: (any) -> ()): any
	return {
		name = name,
		cost = at,
		buy = function(s)
			s.balance += at
			apply(s)
		end,
	}
end

function Model.goals(state: any): { any }
	local config, goals, slowest = state.config, {}, 0
	for _, item in config.collection.collectibles do
		local at = expected(config, item)
		slowest = math.max(slowest, at)
		if not state.found[item.id] then
			table.insert(
				goals,
				goal(`find {item.id}`, at, function(s)
					s.found[item.id] = true
				end)
			)
		end
	end
	if #goals == 0 then
		local n = state.lap * 2 -- every wisp rolled n times: the slowest one sets the pace
		table.insert(
			goals,
			goal(`index lap x{n}`, slowest * n, function(s)
				s.lap = n
			end)
		)
	end
	local pull = pityPull(config)
	table.insert(goals, goal(`{config.pity.rarity} or rarer`, state.balance + pull, function() end))
	return goals
end

return Model
