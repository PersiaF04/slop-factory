--!strict
-- Tower defence HUD goals: always a next goal reachable in under 2 minutes (the next wave, an
-- affordable level-up, or starting a match) plus a longer one (a loadout level milestone, then
-- every owned unit maxed). Coins-only goals: nothing on the HUD points at a paid summon.
-- Pure and display only: the client reads its synced copies; the server owns the data.

local Meta = require("./Meta")
local Rules = require("./Rules")

local Goals = {}

-- HUD strings (translated through the string table, never literals in the client).
Goals.TEXT = {
	start = "Start a match: +%d Coins a wave",
	send = "Send wave %d of %d",
	clear = "Clear wave %d of %d",
	level = "Level up %s to Lv %d",
	milestone = "Loadout to Lv %d: %d/%d units",
	maxed = "Every unit to Lv %d: %d/%d",
	ascend = "Ascend a Lv %d unit: +%d%% Coins for good",
	master = "Win on %s with a maxed loadout",
	streak = "Day %d streak: +%d Coins tomorrow",
	event = "Weekend event: x%g match Coins",
	away = "While you were away: +%d Coins",
}

-- True while a match is running (the client's snapshot before any match has 0 lives).
local function inMatch(snapshot: any): boolean
	return snapshot ~= nil and snapshot.lives > 0 and snapshot.result == nil
end

-- The cheapest level-up among loadout units that `coins` covers, or nil.
local function affordable(config: any, profile: any, coins: number): (any, number)
	local best, bestCost = nil, math.huge
	for _, id in profile.loadout do
		local level = profile.units[id]
		if level and level < config.levels.max then
			local cost = Meta.levelCost(config, level)
			if cost <= coins and cost < bestCost then
				best, bestCost = Rules.byId(config.collection.collectibles, id), cost
			end
		end
	end
	return best, if best then profile.units[best.id] + 1 else 0
end

-- The short goal: the match's next wave, else a level-up you can buy now, else a match.
function Goals.short(config: any, profile: any, coins: number, snapshot: any): string
	local total = config.match.waves
	if inMatch(snapshot) then
		if snapshot.wave == 0 or (next(snapshot.enemies) == nil and snapshot.wave < total) then
			return string.format(Goals.TEXT.send, snapshot.wave + 1, total)
		end
		return string.format(Goals.TEXT.clear, snapshot.wave, total)
	end
	local unit, level = affordable(config, profile, coins)
	if unit then
		return string.format(Goals.TEXT.level, unit.name, level)
	end
	return string.format(Goals.TEXT.start, config.rewards.perWave)
end

-- The long goal: the next 5-level milestone for the whole loadout, then ascending a maxed unit
-- (when the spec has `levels.ascend`), else every owned unit at max, then the hardest win.
function Goals.long(config: any, profile: any): string
	local max, lowest = config.levels.max, math.huge
	for _, id in profile.loadout do
		lowest = math.min(lowest, profile.units[id] or 1)
	end
	if lowest < max then
		local target = math.min((math.floor(lowest / 5) + 1) * 5, max)
		local reached = 0
		for _, id in profile.loadout do
			reached += if (profile.units[id] or 1) >= target then 1 else 0
		end
		return string.format(Goals.TEXT.milestone, target, reached, #profile.loadout)
	elseif config.levels.ascend then -- the loadout is maxed: the endless prestige goal
		return string.format(Goals.TEXT.ascend, max, math.floor(config.levels.ascend * 100))
	end
	local owned, maxed = 0, 0
	for _, level in profile.units do
		owned += 1
		maxed += if level >= max then 1 else 0
	end
	if maxed < owned then
		return string.format(Goals.TEXT.maxed, max, maxed, owned)
	end
	return string.format(Goals.TEXT.master, config.difficulties[#config.difficulties].name)
end

-- Both goals on two lines, for the HUD label, then the daily streak once one is running and
-- the weekend event while it runs (`boost`, from the server's EventBoost attribute).
function Goals.hud(config: any, profile: any, coins: number, snapshot: any, boost: number?): string
	local text = `{Goals.short(config, profile, coins, snapshot)}\n{Goals.long(config, profile)}`
	if (profile.streak or 0) > 0 then
		text ..= "\n" .. string.format(Goals.TEXT.streak, profile.streak, profile.tomorrow)
	end
	if (profile.away or 0) > 0 then
		text ..= "\n" .. string.format(Goals.TEXT.away, profile.away)
	end
	if (boost or 0) > 0 then
		text ..= "\n" .. string.format(Goals.TEXT.event, 1 + (boost :: number))
	end
	return text
end

return Goals
