--!strict
-- Pure fighter rules: server-paced stat training, ranks by total stats and technique unlocks.
-- data.stats[stat] counts training points; data.trainedAt is the server time of the last train.

local Rules = {}

-- Trains one stat. The server passes its own clock and multiplier (passes, events); a train
-- inside the cooldown, or of an unknown stat, does nothing.
function Rules.train(
	config: any,
	data: any,
	stat: string,
	now: number,
	multiplier: number
): (boolean, string?)
	if not table.find(config.stats, stat) then
		return false, "unknown stat"
	end
	if
		data.trainedAt
		and now - data.trainedAt < config.train.cooldown
		and now >= data.trainedAt
	then
		return false, "too fast"
	end
	data.stats = data.stats or {}
	data.stats[stat] = (data.stats[stat] or 0) + config.train.gain * math.max(1, multiplier)
	data.trainedAt = now
	return true
end

-- Training multiplier from owned passes (`owns(passId)`); perks multiply together.
function Rules.perks(config: any, owns: (number) -> boolean): number
	local train = 1
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			train *= pass.perk.train or 1
		end
	end
	return train
end

function Rules.total(config: any, data: any): number
	local total = 0
	for _, stat in config.stats do
		total += data.stats and data.stats[stat] or 0
	end
	return total
end

-- The highest rank whose total is met.
function Rules.rank(config: any, total: number): any
	local reached = config.ranks[1]
	for _, rank in config.ranks do
		if total >= rank.total then
			reached = rank
		end
	end
	return reached
end

-- Techniques whose stat has reached their requirement, in config order.
function Rules.techniques(config: any, data: any): { any }
	local unlocked = {}
	for _, technique in config.techniques do
		if (data.stats and data.stats[technique.stat] or 0) >= technique.requires then
			table.insert(unlocked, technique)
		end
	end
	return unlocked
end

-- A fresh save: no coins, untrained stats and no timers.
function Rules.defaults(config: any): { [string]: any }
	local currencies, stats = {}, {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	for _, stat in config.stats do
		stats[stat] = 0
	end
	return { currencies = currencies, stats = stats, trainedAt = 0, hitAt = 0, transformedAt = 0 }
end

-- What the HUD shows: stats, total, rank, unlocked technique ids and the last tier.
function Rules.view(config: any, data: any): { [string]: any }
	local total = Rules.total(config, data)
	local rank = Rules.rank(config, total)
	local techniques = {}
	for _, technique in Rules.techniques(config, data) do
		table.insert(techniques, technique.id)
	end
	return {
		stats = data.stats,
		total = total,
		rank = rank.id,
		rankName = rank.name,
		techniques = techniques,
		transformedAt = data.transformedAt or 0,
		tier = data.transform and data.transform.tier, -- the tier started last
	}
end

-- Action product handlers by grant.action, for Monetization (never yield, true once applied).
-- `clock` is the server time source; Raid is required lazily because Raid requires this module.
function Rules.actions(config: any, clock: (() -> number)?): { [string]: (any, any, any) -> boolean }
	return {
		transform = function(_, data)
			local Raid = require("./Raid")
			return Raid.force(config, data, (clock or os.time)())
		end,
	}
end

return Rules
