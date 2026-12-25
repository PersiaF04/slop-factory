-- Tame genre model for the economy simulator. Bond is never spent: it piles up on followers and
-- opens zones, so `balance` is the total bond earned and every goal costs "balance + what it
-- still needs" and refunds its cost. Goals: tame into a free roster slot (a few seconds: free
-- here), the next follower level, the next zone, and releasing a max-level creature (the
-- prestige; marked as the rebirth). Uses the template's own Rules so the two cannot drift apart.
local Rules = require("../../../templates/tame/src/shared/Rules")

local Model = {}

function Model.start(config: any, _player: any): any
	-- Onboarding guarantees a lure, so the player starts with one Common follower.
	local first = config.collection.collectibles[1]
	local data = Rules.defaults()
	data.roster.c1, data.nextUid = { id = first.id, bond = 0, following = true }, 1
	return { config = config, data = data, balance = 0, seen = 0, owned = { [first.id] = true } }
end

-- Shares the bond earned since the last goal between the followers (they bond in parallel).
local function advance(state: any)
	local followers = Rules.followers(state.data)
	local gained = state.balance - state.seen
	for _, uid in followers do
		state.data.roster[uid].bond += gained / #followers
	end
	state.seen = state.balance
end

-- Keeps the followers the creatures furthest from max level (the maxed ones wait to be released).
local function refollow(state: any)
	local config, data = state.config, state.data
	local open = {}
	for uid, creature in data.roster do
		creature.following = nil
		if Rules.level(config, creature.bond) < config.bond.maxLevel then
			table.insert(open, uid)
		end
	end
	table.sort(open)
	for i = 1, math.min(#open, config.roster.follow) do
		data.roster[open[i]].following = true
	end
end

function Model.income(state: any): number
	return #Rules.followers(state.data) * Rules.bondRate(state.config, state.data)
end

local function goal(state: any, name: string, needed: number, apply: (any) -> (), rebirth: boolean?)
	local cost = state.balance + math.max(0, needed)
	return {
		name = name,
		cost = cost,
		rebirth = rebirth,
		buy = function(s)
			s.balance += cost -- bond is kept, not spent
			advance(s)
			apply(s)
			refollow(s)
		end,
	}
end

function Model.goals(state: any): { any }
	local config, data, goals = state.config, state.data, {}
	if Rules.rosterSize(data) < config.roster.slots then
		-- A species not yet owned in an open zone, else another of the first zone's (to bond).
		local pick = config.collection.collectibles[1]
		for _, creature in config.collection.collectibles do
			if not state.owned[creature.id] and Rules.canEnter(config, data, creature.zone) then
				pick = creature
				break
			end
		end
		table.insert(
			goals,
			goal(state, `tame {pick.id}`, 0, function(s)
				s.data.nextUid += 1
				s.data.roster[`c{s.data.nextUid}`] = { id = pick.id, bond = 0 }
				s.owned[pick.id] = true
			end)
		)
	end
	for uid, creature in data.roster do
		local level = Rules.level(config, creature.bond)
		if level >= config.bond.maxLevel then
			table.insert(
				goals,
				goal(state, `rebirth {data.blessings + 1}: release {creature.id}`, 0, function(s)
					Rules.release(config, s.data, uid)
				end, true)
			)
		elseif creature.following then
			local needed = (level * config.bond.perLevel - creature.bond) * #Rules.followers(data)
			table.insert(goals, goal(state, `level {level + 1}`, needed, function() end))
		end
	end
	local zoneBond = Rules.zoneBond(config, data.roster, data.blessings)
	for _, zone in config.zones do
		if zoneBond < zone.bond then
			table.insert(goals, goal(state, `zone {zone.id}`, zone.bond - zoneBond, function() end))
			break
		end
	end
	return goals
end

return Model
