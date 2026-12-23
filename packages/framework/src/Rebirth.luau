--!strict
-- Rebirth formula from the game spec: cost = floor(baseCost * growth ^ rebirths).
-- Rebirthing zeroes the `reset` currencies and adds `bonusPerRebirth` to the rebirth multiplier.

local Economy = require("./Economy")

export type Config = {
	currency: string,
	baseCost: number,
	growth: number,
	bonusPerRebirth: number,
	reset: { string },
}

local Rebirth = {}

function Rebirth.cost(config: Config, rebirths: number): number
	return math.floor(config.baseCost * config.growth ^ rebirths)
end

-- Bonus for the "rebirth" source of a Multipliers stack.
function Rebirth.bonus(config: Config, rebirths: number): number
	return config.bonusPerRebirth * rebirths
end

-- Server-side handler for a rebirth intent (the remote takes no arguments).
function Rebirth.perform(
	config: Config,
	economy: Economy.Economy,
	owner: any,
	data: any
): (boolean, string?)
	local rebirths = data.rebirths or 0
	local cost = Rebirth.cost(config, rebirths)
	if not economy:canAfford(data, config.currency, cost) then
		return false, "cannot afford rebirth"
	end
	local deltas = {}
	if not table.find(config.reset, config.currency) then
		table.insert(deltas, { currency = config.currency, amount = -cost, reason = "Rebirth" })
	end
	for _, currency in config.reset do
		local balance = economy:balance(data, currency)
		table.insert(deltas, { currency = currency, amount = -balance, reason = "Rebirth" })
	end
	local ok, reason = economy:applyAll(owner, data, deltas)
	if ok then
		data.rebirths = rebirths + 1
	end
	return ok, reason
end

return Rebirth
