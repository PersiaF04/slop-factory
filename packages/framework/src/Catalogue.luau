--!strict
-- Developer products and game passes from the game spec, validated at startup.
--   products: { { id, name, grant = { currency, amount } | { action } } }
--   (an action product, e.g. skip a stage, is granted by a game-supplied handler)
--   passes:   { { id, name, perk } }   -- perk is read by the template (e.g. a multiplier)
--   either may carry `price`, its Robux price, which the scorecard checks against the ladder
--   `id = 0` marks an entry not created on Roblox yet: it is checked but left out of the
--   index, so no receipt or ownership lookup ever reaches it

export type Catalogue = { products: { [number]: any }, passes: { [number]: any } }

local Catalogue = {}

local function positiveInteger(value: any): boolean
	return type(value) == "number" and value > 0 and value % 1 == 0 and value < math.huge
end

local function index(
	entries: { any }?,
	kind: string,
	names: { [string]: boolean }
): { [number]: any }
	local byId = {}
	for i, entry in (entries or {}) :: { any } do
		local pending = entry.id == 0
		assert(pending or positiveInteger(entry.id), `{kind} {i}: id must be a positive integer`)
		assert(type(entry.name) == "string" and entry.name ~= "", `{kind} {entry.id}: missing name`)
		assert(pending or byId[entry.id] == nil, `{kind} {entry.id}: duplicate id`)
		local price = entry.price
		assert(
			price == nil or positiveInteger(price),
			`{kind} {entry.id}: price must be whole Robux`
		)
		assert(not names[entry.name], `{kind} {entry.id}: duplicate name {entry.name}`)
		names[entry.name] = true
		if not pending then
			byId[entry.id] = entry
		end
	end
	return byId
end

function Catalogue.new(spec: any, currencies: { string }): Catalogue
	local names = {}
	local products = index(spec.products, "product", names)
	for _, product in spec.products or {} do -- pending products are checked too
		local id, grant = product.id, product.grant
		assert(type(grant) == "table", `product {id}: missing grant`)
		if grant.action ~= nil then
			assert(
				type(grant.action) == "string" and grant.action ~= "",
				`product {id}: bad action`
			)
			continue
		end
		assert(
			table.find(currencies, grant.currency),
			`product {id}: unknown currency {grant.currency}`
		)
		assert(positiveInteger(grant.amount), `product {id}: amount must be a positive integer`)
	end
	return { products = products, passes = index(spec.passes, "pass", names) }
end

return Catalogue
