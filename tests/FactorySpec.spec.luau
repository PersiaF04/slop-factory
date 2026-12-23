local fs = require("@lune/fs")
local Spec = require("../tools/factory/spec")

local SAMPLE = fs.readFile("games/kite-rush/spec.yaml")

local function errorsFor(from: string, to: string)
	local text = string.gsub(SAMPLE, from, to, 1)
	local spec, errors = Spec.parse(text, "simulator")
	return spec, table.concat(errors, "\n")
end

return function(t)
	t.test("the sample spec is valid", function()
		local spec, errors = Spec.parse(SAMPLE, "simulator")
		t.expect(spec ~= nil and #errors == 0, table.concat(errors, "\n"))
		t.expect(spec.slug == "kite-rush" and #spec.zones == 3 and spec.train.cooldown == 0.2)
	end)

	t.test("invalid specs fail with the field name", function()
		for _, case in
			{
				{ "slug: kite%-rush", "slug: Kite Rush", "slug: has an invalid format" },
				{ 'primary: "#4dabf7"', "primary: blue", "theme.primary: has an invalid format" },
				{ "cost: 5000", "cost: -5", "zones[2].cost: must be >= 0" },
				{ "base: 1", "base: one", "train.base: expected integer" },
				{
					"cost: 0, bonus",
					"cost: 10, bonus",
					"zones[1].cost: the first zone must be free",
				},
				{
					"currency: Breeze, cost: 500",
					"currency: Gold, cost: 500",
					"egg.currency: unknown currency Gold",
				},
				{ "rarity: Rare", "rarity: Epic", "collection: " },
				{ "currency: Gems, amount: 100", "currency: Gems, amount: 0", "monetization: " },
				{ "template: simulator", "template: racer", "template: must be one of simulator" },
				{ "slots: 3 }", "slots: 3, pets: 9 }", "inventory.pets: is not allowed" },
			}
		do
			local spec, errors = errorsFor(case[1], case[2])
			t.expect(spec == nil and string.find(errors, case[3], 1, true), `{case[2]} -> {errors}`)
		end
	end)

	t.test("broken YAML is reported, not thrown", function()
		local spec, errors = Spec.parse("zones: [", "simulator")
		t.expect(spec == nil and string.find(errors[1], "invalid YAML", 1, true))
	end)
end
