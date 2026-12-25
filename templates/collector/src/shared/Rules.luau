--!strict
-- Pure collector rules: base slots and passive income.
-- Placed characters are the inventory's equipped items (Inventory slots = base slots).

local Rules = {}

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return { currencies = currencies, inventory = {}, nextUid = 0 }
end

-- Base slots for a player: the config's slots plus every owned pass's `slots` perk.
function Rules.slots(config: any, owns: (passId: number) -> boolean): number
	local slots = config.base.slots
	for _, pass in config.monetization.passes do
		if pass.perk.slots and owns(pass.id) then
			slots += pass.perk.slots
		end
	end
	return slots
end

-- Summed `bonus` perk of owned passes (Double Cash adds 1).
function Rules.passBonus(config: any, owns: (passId: number) -> boolean): number
	local bonus = 0
	for _, pass in config.monetization.passes do
		if pass.perk.bonus and owns(pass.id) then
			bonus += pass.perk.bonus
		end
	end
	return bonus
end

-- Cash per second from placed characters, skipping uids being carried off by a thief.
function Rules.income(
	collection: any,
	data: any,
	carried: { [string]: boolean },
	bonus: number
): number
	local total = 0
	for uid, item in data.inventory or {} do
		if item.equipped and not carried[uid] then
			total += collection.byId[item.id].income or 0
		end
	end
	return math.floor(total * (1 + bonus))
end

return Rules
