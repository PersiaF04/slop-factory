--!strict
-- Pure raise rules: care stat decay (with the offline cap), growth stages and evolution.
-- data.stats[stat] is 0..care.max; data.growth counts growth points; data.cared[stat] counts
-- care actions per stat; data.evolution is the chosen branch id once evolved.

local Rules = {}

-- Applies `seconds` of decay to every care stat. Offline decay counts at most
-- care.offline.seconds and stops at care.offline.floor (a stat already lower stays put).
-- A clock that went backwards decays nothing.
function Rules.decay(config: any, stats: any, seconds: number, offline: boolean)
	local care = config.care
	seconds = math.max(0, seconds)
	if offline then
		seconds = math.min(seconds, care.offline.seconds)
	end
	for stat, perMinute in care.decay do
		local value = stats[stat] or care.max
		local floor = if offline then math.min(value, care.offline.floor) else 0
		stats[stat] = math.max(floor, value - perMinute * seconds / 60)
	end
end

-- The growth stage reached with `growth` points: the last one whose threshold is met.
function Rules.stage(config: any, growth: number): any
	local reached = config.stages[1]
	for _, stage in config.stages do
		if growth >= stage.growth then
			reached = stage
		end
	end
	return reached
end

-- The evolution branch whose stat got the most care actions; ties go to the first listed.
function Rules.branch(config: any, cared: any): any
	local best, most = nil, -1
	for _, branch in config.evolutions.branches do
		local count = cared[branch.stat] or 0
		if count > most then
			best, most = branch, count
		end
	end
	return best
end

-- Locks in the evolution once growth reaches it; returns the branch when it happens now.
-- An evolved creature never changes branch.
function Rules.evolve(config: any, data: any): any
	if data.evolution or data.growth < config.evolutions.growth then
		return nil
	end
	local branch = Rules.branch(config, data.cared)
	data.evolution = branch.id
	return branch
end

-- What the creature looks like now: its evolution branch, else its stage.
function Rules.form(config: any, data: any): any
	for _, branch in config.evolutions.branches do
		if branch.id == data.evolution then
			return branch
		end
	end
	return Rules.stage(config, data.growth)
end

return Rules
