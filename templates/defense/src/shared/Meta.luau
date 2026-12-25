--!strict
-- Between-match progression: owned units and their levels (data.units[id] = level), summons,
-- level-ups and the loadout. Server-only writes; the client reads it for display.

local Meta = {}

function Meta.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	local starter = config.loadout.starter
	return { currencies = currencies, units = { [starter] = 1 }, loadout = { starter } }
end

-- Summon roll sources, for the paid random items gate (#93). Summons are paid when a
-- product grants the summon currency.
function Meta.rollSources(config: any): { any }
	local paid = false
	for _, product in config.monetization.products do
		paid = paid or product.grant.currency == config.summon.currency
	end
	return { { name = "Summon", rarities = config.collection.rarities, paid = paid } }
end

-- Gives a unit: a new one starts at level 1, a duplicate adds a level up to the max.
function Meta.give(config: any, data: any, unitId: string)
	data.units[unitId] = math.min((data.units[unitId] or 0) + 1, config.levels.max)
end

-- One summon: spends `cost` (the summon's, or a direct-buy price) and gives `unitId`, which
-- the server picked (an Odds roll, or the restricted player's choice; see RandomPolicy).
function Meta.summon(
	config: any,
	economy: any,
	owner: any,
	data: any,
	unitId: string,
	cost: number?
): (boolean, string?)
	local delta = {
		currency = config.summon.currency,
		amount = -(cost or config.summon.cost),
		reason = "Shop",
	}
	local ok, reason = economy:apply(owner, data, delta)
	if ok then
		Meta.give(config, data, unitId)
	end
	return ok, reason
end

return Meta
