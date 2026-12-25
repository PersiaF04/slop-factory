-- README freshness: every template, tool and spec field the repo has is named in README.md,
-- and the tagline names every genre template and every non-default style.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Style = require("../packages/framework/src/Style")

local SCHEMAS = "tools/factory/schemas"
-- Fields tools/factory/spec.luau adds to every template's schema.
local SHARED_FIELDS = { "uniqueMechanic", "audience", "style", "promo", "social" }

local function sorted(names: { string }): { string }
	table.sort(names)
	return names
end

return function(t)
	local readme = fs.readFile("README.md")
	local tagline = string.lower(string.match(readme, "\n([^\n]*from specs%.)\n") or "")

	local function mentions(text: string, word: string): boolean
		return string.find(text, `%f[%w]{word}%f[%W]`) ~= nil
	end

	t.test("README has a tagline", function()
		t.expect(tagline ~= "", "README.md lacks the '... from specs.' tagline")
	end)

	t.test("README lists each template once in the template table", function()
		local rows = {}
		for name in string.gmatch(readme, "\n| `(%l+)` |") do
			t.expect(
				not rows[name],
				`README.md lists template \`{name}\` twice; keep the newer row`
			)
			rows[name] = true
		end
	end)

	t.test("README names every template, also in the tagline", function()
		for _, name in sorted(fs.readDir("templates")) do
			t.expect(
				string.find(readme, `\`{name}\``, 1, true),
				`README.md lacks template \`{name}\``
			)
			t.expect(mentions(tagline, name), `README tagline lacks the {name} genre`)
		end
	end)

	t.test("README tagline names every non-default style", function()
		for _, name in Style.NAMES do
			t.expect(
				name == "classic" or mentions(tagline, name),
				`README tagline lacks the {name} style`
			)
		end
	end)

	t.test("README's factory loop numbers each step once, in order", function()
		-- A merge that keeps both sides of a step leaves it twice; one line per step.
		local expected = 1
		for number in string.gmatch(readme, "\n(%d+)%. %*%*") do
			t.expect(
				tonumber(number) == expected,
				`factory loop step {number} where {expected} belongs`
			)
			expected += 1
		end
		t.expect(expected > 1, "README.md lacks the numbered factory loop")
	end)

	t.test("README names every tool", function()
		for _, name in sorted(fs.readDir("tools")) do
			t.expect(string.find(readme, `tools/{name}`, 1, true), `README.md lacks tools/{name}`)
		end
	end)

	t.test("README names every spec field", function()
		local fields = table.clone(SHARED_FIELDS)
		for _, file in sorted(fs.readDir(SCHEMAS)) do
			local schema = serde.decode("json", fs.readFile(`{SCHEMAS}/{file}`))
			for field in schema.properties do
				table.insert(fields, field)
			end
		end
		for _, field in fields do
			t.expect(
				string.find(readme, `\`{field}\``, 1, true),
				`README.md lacks spec field \`{field}\``
			)
		end
	end)
end
