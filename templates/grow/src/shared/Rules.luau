--!strict
-- Pure grow rules: planting and real-time growth.
-- data.seeds[id] counts owned seeds; data.beds[tostring(i)] is { seed, plantedAt, growSeconds } or nil;
-- data.crops lists harvested crops waiting to be sold. Times are server
-- os.time() seconds, saved with the plot, so growth continues while the owner is offline.

local Rules = {}

function Rules.seed(config: any, id: string): any
	for _, seed in config.seeds do
		if seed.id == id then
			return seed
		end
	end
	return nil
end

-- Planting spots: the plot's own plus any pass bonus.
function Rules.slots(config: any, data: any, bonus: number?): number
	return config.slots + (data.extraSlots or 0) + (bonus or 0)
end

-- Plants one owned seed in an empty bed. `growth` scales the timer (0.5 = twice as fast)
-- and is fixed at planting time.
function Rules.plant(
	config: any,
	data: any,
	bed: number,
	id: string,
	now: number,
	growth: number?,
	bonus: number?
): (boolean, string?)
	local seed = Rules.seed(config, id)
	if not seed then
		return false, "unknown seed"
	end
	if bed < 1 or bed > Rules.slots(config, data, bonus) or bed % 1 ~= 0 then
		return false, "no such bed"
	end
	if data.beds[tostring(bed)] then
		return false, "bed in use"
	end
	if (data.seeds[id] or 0) < 1 then
		return false, "no seed"
	end
	data.seeds[id] -= 1
	local seconds = math.max(1, math.ceil(seed.growSeconds * (growth or 1)))
	data.beds[tostring(bed)] = { seed = id, plantedAt = now, growSeconds = seconds }
	return true, nil
end

-- Growth from 0 to 1. A clock that went backwards counts as no progress.
function Rules.progress(planting: any, now: number): number
	return math.clamp((now - planting.plantedAt) / planting.growSeconds, 0, 1)
end

function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return { currencies = currencies, seeds = {}, beds = {}, crops = {}, extraSlots = 0 }
end

return Rules
