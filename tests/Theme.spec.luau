-- Theme (#778): one HUD look per game from the spec palette.
local Theme = require("../packages/framework/src/Theme")
local Style = require("../packages/framework/src/Style")

return function(t)
	local theme = Theme.fromSpec({ primary = "#4dabf7", accent = "#ffd43b" })

	t.test("every surface is palette-derived, never grey", function()
		for key, colour in theme do
			if key == "font" or key == "text" or type(colour) ~= "string" then
				continue
			end
			local r = tonumber(colour:sub(2, 3), 16) or 0
			local g = tonumber(colour:sub(4, 5), 16) or 0
			local b = tonumber(colour:sub(6, 7), 16) or 0
			t.expect(
				not (r == g and g == b and colour ~= theme.ink),
				`{key} {colour} is a grey`
			)
		end
		t.expect(theme.ink == "#ffffff", "ink is white")
		t.expect(theme.secondary ~= theme.primary, "secondary is a lifted primary")
		t.expect(theme.shade ~= theme.outline, "shade lightens the outline")
	end)

	t.test("honours a secondary from the spec and the preset font", function()
		local named = Theme.fromSpec(
			{ primary = "#5f3dc4", accent = "#63e6be", secondary = "#b197fc" },
			Style.get("anime")
		)
		t.expect(named.secondary == "#b197fc", "spec secondary wins")
		t.expect(named.font == "Bangers", "anime preset font")
		t.expect(theme.font == "FredokaOne", "classic default")
		t.expect(theme.text.small >= 14, "phone text floor holds")
	end)

	t.test("abbrev shortens counters", function()
		t.expect(Theme.abbrev(42) == "42", "plain under 1K")
		t.expect(Theme.abbrev(1200) == "1.2K", "thousands")
		t.expect(Theme.abbrev(3400000) == "3.4M", "millions")
		t.expect(Theme.abbrev(999) == "999", "under the K cut")
	end)
end
