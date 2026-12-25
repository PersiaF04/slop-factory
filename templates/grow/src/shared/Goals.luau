--!strict
-- Grow HUD goals: always a next goal reachable in a couple of minutes, plus a longer one
-- (the next plot expansion, then the next weather event's mutation boost), so a session
-- never stalls. Pure and display only: the client reads its synced garden view.

local Rules = require("./Rules")

local Goals = {}

-- HUD strings (translated through the string table, never literals in the client).
Goals.TEXT = {
	daily = "Claim day %d reward (+%d)",
	tomorrow = "Tomorrow: day %d (+%d)",
	sell = "Sell %d crops at the stand",
	harvest = "Harvest your %s",
	plant = "Plant your %s",
	buy = "Buy a %s seed (%d)",
	ripe = "%s ripe in %ds",
	restock = "Seed shop restocks in %ds",
	expand = "Save %d/%d to expand your plot",
	compost = "Save %d/%d for compost level %d (+%d%% sell)",
	expandButton = "Expand (%d)",
	compostButton = "Compost L%d (%d)",
	expanded = "Fully expanded",
	pity = "Sure mutation in %d harvests",
	pityNext = "Next harvest mutates!",
	weather = "%s in %ds: mutations x%d",
	storm = "%s now: mutations x%d for %ds",
	index = "Crop index %d/%d: finish a set for +%d%% sell",
	unknown = "???",
	indexButton = "Index %d/%d (%d%%)",
	visit = "Visit %s",
	alone = "No gardens to visit yet",
	home = "Home",
	rare = "%s harvested a %s %s!",
	trade = "Trade nearby",
	theirs = "Their offer: %s",
	offerCrop = "Offer %s (have %d)",
	clearOffer = "Clear my offer: %s",
	confirm = "Confirm trade",
	confirmed = "Confirmed, waiting",
	cancel = "Cancel trade",
	nothing = "nothing",
	setDone = "%s set +%d%%: %s",
	setOpen = "%s %d/%d: %s",
}

local function emptyBed(view: any): boolean
	for bed = 1, view.slots do
		if not view.beds[tostring(bed)] then
			return true
		end
	end
	return false
end

-- The short goal for the garden `view` (Rules.view), the owner's `coins` and `now`.
function Goals.short(config: any, view: any, coins: number, now: number): string
	if view.daily and view.daily.ready then
		return string.format(Goals.TEXT.daily, view.daily.day, view.daily.reward)
	end
	if view.crops > 0 then
		return string.format(Goals.TEXT.sell, view.crops)
	end
	local soonest, wait = nil, math.huge
	for _, planting in view.beds do
		local left = planting.plantedAt + planting.growSeconds - now
		if left <= 0 then
			return string.format(Goals.TEXT.harvest, Rules.seed(config, planting.seed).name)
		elseif left < wait then
			soonest, wait = planting, left
		end
	end
	local free = emptyBed(view)
	for _, seed in config.seeds do
		if free and (view.seeds[seed.id] or 0) > 0 then
			return string.format(Goals.TEXT.plant, seed.name)
		end
	end
	-- The dearest seed in stock the owner can afford (the best crop they can start now).
	local buy = nil
	for _, seed in config.seeds do
		if free and (view.shop.stock[seed.id] or 0) > 0 and coins >= seed.cost then
			buy = seed
		end
	end
	if buy and (not soonest or wait > 30) then
		return string.format(Goals.TEXT.buy, buy.name, buy.cost)
	elseif soonest then
		local name = Rules.seed(config, soonest.seed).name
		return string.format(Goals.TEXT.ripe, name, math.ceil(wait))
	end
	return string.format(Goals.TEXT.restock, math.max(0, math.ceil(view.shop.restockAt - now)))
end

-- The long goal: the next expansion, the crop index, the next compost level, then the next
-- weather event and its mutation boost.
function Goals.long(config: any, view: any, coins: number, now: number): string
	if view.expansionCost then
		return string.format(
			Goals.TEXT.expand,
			math.min(coins, view.expansionCost),
			view.expansionCost
		)
	end
	local found, total = Rules.indexProgress(config, view)
	if found < total then
		local bonus = math.floor(config.index.setBonus * 100)
		return string.format(Goals.TEXT.index, found, total, bonus)
	end
	if view.compostCost then
		local bonus = math.floor(config.compost.bonus * 100 + 0.5)
		local cost = view.compostCost
		return string.format(
			Goals.TEXT.compost,
			math.min(coins, cost),
			cost,
			view.compost + 1,
			bonus
		)
	end
	local weather, every = config.weather, config.weather.every
	local current = Rules.weather(config, now)
	if current then
		local left = weather.lasts - now % every
		return string.format(Goals.TEXT.storm, current.id, current.boost, math.ceil(left))
	end
	local nextAt = (now // every + 1) * every
	local event = Rules.weather(config, nextAt)
	return string.format(Goals.TEXT.weather, event.id, math.ceil(nextAt - now), event.boost)
end

-- The pity meter: harvests left before a sure mutation, or nil when the spec has no pity.
function Goals.pity(config: any, view: any): string?
	local pity = config.mutationPity
	if not pity then
		return nil
	end
	local left = math.max(1, pity - view.dry)
	return if left == 1 then Goals.TEXT.pityNext else string.format(Goals.TEXT.pity, left)
end

-- One index line per seed: found variants by name, missing ones as silhouettes (???).
function Goals.index(config: any, index: any): { string }
	local lines = {}
	for _, seed in config.seeds do
		local names, found = {}, 0
		for _, variant in Rules.variants(config, seed.id) do
			local seen = index[variant.key]
			found += if seen then 1 else 0
			table.insert(names, if seen then variant.mutation or seed.name else Goals.TEXT.unknown)
		end
		local list = table.concat(names, ", ")
		table.insert(
			lines,
			if found == #names
				then string.format(Goals.TEXT.setDone, seed.name, config.index.setBonus * 100, list)
				else string.format(Goals.TEXT.setOpen, seed.name, found, #names, list)
		)
	end
	return lines
end

-- A crop's name from its variant key: "Giant Glowbean", or just "Glowbean" when plain.
function Goals.crop(config: any, key: string): string
	local id, mutation = string.match(key, "^([^/]+)/(.+)$")
	local seed = Rules.seed(config, id or key)
	local name = if seed then seed.name else key
	return if mutation and mutation ~= "Plain" then `{mutation} {name}` else name
end

-- An offer as text for the trade panel.
function Goals.offer(config: any, keys: { string }): string
	local names = {}
	for _, key in keys do
		table.insert(names, Goals.crop(config, key))
	end
	return if #names > 0 then table.concat(names, ", ") else Goals.TEXT.nothing
end

-- Both goals on two lines, for the HUD label.
function Goals.hud(config: any, view: any, coins: number, now: number): string
	return `{Goals.short(config, view, coins, now)}\n{Goals.long(config, view, coins, now)}`
end

return Goals
