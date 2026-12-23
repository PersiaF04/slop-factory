local Schema = require("../tools/factory/schema")

local SCHEMA = {
	type = "object",
	required = { "slug", "zones" },
	additionalProperties = false,
	properties = {
		slug = { type = "string", ["x-luaPattern"] = "^[a-z][a-z0-9%-]*$" },
		mode = { enum = { "easy", "hard" } },
		zones = {
			type = "array",
			minItems = 1,
			items = {
				type = "object",
				required = { "id", "cost" },
				properties = {
					id = { type = "string", minLength = 1 },
					cost = { type = "integer", minimum = 0 },
					bonus = { type = "number", exclusiveMinimum = 0, maximum = 10 },
				},
			},
		},
	},
}

local function errors(value)
	return table.concat(Schema.validate(SCHEMA, value), "\n")
end

return function(t)
	t.test("valid documents have no errors", function()
		t.expect(
			errors({ slug = "kite-rush", mode = "easy", zones = { { id = "meadow", cost = 0 } } })
				== ""
		)
	end)

	t.test("errors name the field path", function()
		local found = errors({
			slug = "Kite Rush",
			mode = "medium",
			extra = true,
			zones = { { id = "", cost = -1 }, { cost = 2.5, bonus = 0 } },
		})
		for _, expected in
			{
				"slug: has an invalid format",
				"mode: must be one of easy, hard",
				"extra: is not allowed",
				"zones[1].id: must have at least 1 characters",
				"zones[1].cost: must be >= 0",
				"zones[2].id: is required",
				"zones[2].cost: expected integer",
				"zones[2].bonus: must be > 0",
			}
		do
			t.expect(string.find(found, expected, 1, true), `missing "{expected}" in:\n{found}`)
		end
	end)

	t.test("missing and mistyped roots", function()
		t.expect(errors({}) == "slug: is required\nzones: is required")
		t.expect(errors({ slug = "a", zones = {} }) == "zones: needs at least 1 items")
		t.expect(errors({ slug = "a", zones = { a = 1 } }) == "zones: expected array")
		t.expect(errors("spec") == "(root): expected object")
	end)
end
