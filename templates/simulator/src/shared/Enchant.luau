--!strict
-- Enchant altar (#888): one `enchant` per critter, paid for with `enchant.currency`
-- (Wind Shards from the Fuse machine). Pure rules; the server calls them.
--
-- Contract: remote `EnchantCritter` carries `{ uid, enchant }`; the server checks the uid's
-- critter is owned, spends `cost` of the currency, and sets `.enchant` on the item — one
-- enchant per critter, a second one replaces the first. `breeze`/`luck` add their `bonus`
-- to the critter's power line; `giant` is a size finish, no power change.

local Enchant = {}

Enchant.ENCHANTS = { "breeze", "luck", "giant" }

Enchant.TEXT = {
	title = "Enchant Altar",
	cost = "%d Wind Shards",
	applied = "%s: %s",
	used = "that critter is enchanted",
}

-- What is wrong with an `enchant:` spec block (empty when it is fine): a known currency and
-- unique enchants in known ids, each priced with a name.
function Enchant.validate(spec: any, currencies: { string }): { string }
	local errors = {}
	if not table.find(currencies, spec.currency or "") then
		table.insert(errors, `currency: unknown {spec.currency}`)
	end
	local ids = {}
	for index, enchant in spec.enchants or {} do
		local path = `enchants[{index}]`
		if ids[enchant.id] then
			table.insert(errors, `{path}.id: duplicate {enchant.id}`)
		elseif not table.find(Enchant.ENCHANTS, enchant.id) then
			table.insert(errors, `{path}.id: unknown {enchant.id}`)
		end
		ids[enchant.id] = true
		if type(enchant.cost) ~= "number" or enchant.cost <= 0 then
			table.insert(errors, `{path}.cost: needs a positive number`)
		end
		if enchant.id == "giant" and enchant.bonus ~= nil then
			table.insert(errors, `{path}.bonus: giant is a finish, no power bonus`)
		end
		if type(enchant.name) ~= "string" or #enchant.name == 0 then
			table.insert(errors, `{path}.name: needs text`)
		end
	end
	return errors
end

-- What an enchant costs, or nil for an unknown id.
function Enchant.cost(spec: any, enchantId: string): number?
	for _, enchant in spec.enchants do
		if enchant.id == enchantId then
			return enchant.cost
		end
	end
	return nil
end

-- The power an enchant adds to a critter (`giant` is cosmetic, so 0).
function Enchant.bonus(spec: any, enchantId: string): number
	for _, enchant in spec.enchants do
		if enchant.id == enchantId then
			return enchant.bonus or 0
		end
	end
	return 0
end

return Enchant
