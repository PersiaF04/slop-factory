--!strict
-- The researched Robux price ladder (docs/research/2026-12-launch.md, item 6; actions A29):
-- passes and developer products sit on its common steps, with 25 and 999 as end steps.
-- A price off the ladder needs a `priceReason` in the spec saying why.
local Ladder = {}

Ladder.STEPS = { 25, 49, 99, 199, 499, 999 }
Ladder.TEXT = "R$25/49/99/199/499/999"

-- One finding per priced pass or product off the ladder without a priceReason, as
-- { path, name, price } in spec order (passes, then products).
function Ladder.off(monetization: any): { { path: string, name: string, price: number } }
	local off = {}
	for _, kind in { "passes", "products" } do
		for index, entry in monetization and monetization[kind] or {} do
			local reason = entry.priceReason
			local explained = type(reason) == "string" and reason ~= ""
			if
				entry.price ~= nil
				and not table.find(Ladder.STEPS, entry.price)
				and not explained
			then
				local path = `monetization.{kind}[{index}].price`
				table.insert(off, { path = path, name = entry.name, price = entry.price })
			end
		end
	end
	return off
end

-- Spec errors for `factory`: each off-ladder price, naming the fix.
function Ladder.errors(monetization: any): { string }
	local errors = {}
	for _, f in Ladder.off(monetization) do
		table.insert(
			errors,
			`{f.path}: R${f.price} is off the {Ladder.TEXT} ladder; move it or add priceReason`
		)
	end
	return errors
end

return Ladder
