-- Paper-craft tokens (#1132): one palette that reads, type that never drops below 14 on a
-- phone, and an event theme derived without touching components.
local Skin = require("../templates/simulator/src/shared/Skin")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("every surface has a text colour at >= 4.5:1", function()
		for name, hex in Theme.base do
			t.expect(string.match(hex, "^#%x%x%x%x%x%x$"), `{name} is #rrggbb`)
			local text = Theme.textOn(Theme.base, name)
			local ratio = Theme.contrast(text, hex)
			t.expect(ratio >= 4.5, `text on {name} is {ratio}:1`)
		end
		t.expect(Theme.textOn(Theme.base, "paper") == Theme.base.ink, "ink on paper")
		t.expect(Theme.textOn(Theme.base, "ink") == Theme.base.chalk, "chalk on ink")
	end)

	t.test("four type roles, rounded headings, Builder Sans numbers, >= 14 on phones", function()
		local n = 0
		for role in Theme.type do
			n += 1
			t.expect(
				Theme.size(role, true) >= 14 and Theme.size(role) >= Theme.size(role, true),
				role
			)
		end
		t.expect(n == 4, "four roles")
		t.expect(string.find(Theme.type.heading.family, "Fredoka", 1, true), "rounded display face")
		t.expect(string.find(Theme.type.number.family, "BuilderSans", 1, true), "builder numbers")
		local Font = {
			new = function(family, weight)
				return { family = family, weight = weight }
			end,
		}
		local Enum = {
			FontWeight = { Regular = 400, Medium = 500, SemiBold = 600, Bold = 700, Heavy = 800 },
		}
		local face = Theme.font("number", Font, Enum)
		-- Bold, not Heavy: Persia asked for the thick text to go (12-27).
		t.expect(face.family == Theme.type.number.family and face.weight == 700, "FontFace")
		for role, row in Theme.type do
			t.expect(Enum.FontWeight[row.weight] <= 700, `{role} is no heavier than Bold`)
		end
	end)

	t.test("three stroke weights and two radii, ascending", function()
		local s, r = Theme.stroke, Theme.radius
		t.expect(s.hairline < s.regular and s.regular < s.bold, "strokes")
		t.expect(r.small < r.large, "radii")
	end)

	t.test("an event theme swaps the accent and tints kraft, base untouched", function()
		local look = Theme.event(Theme.base, "#9b7bff")
		t.expect(look.accent == "#9b7bff" and look.paper == Theme.base.paper, "accent only")
		t.expect(look.kraft ~= Theme.base.kraft and Theme.base.accent == "#ff8a3d", "tinted copy")
		t.expect(Theme.contrast(Theme.textOn(look, "accent"), look.accent) >= 4.5, "reads")
		t.expect(not pcall(Theme.derive, Theme.base, { nope = "#000000" }), "unknown token")
		t.expect(Theme.mix("#000000", "#ffffff", 0.5) == "#808080", "mix")
	end)

	t.test("the #722 skin keeps its colours, now from the tokens", function()
		t.expect(Skin.INK == "ffffff" and Skin.BUTTON == "2457a6" and Skin.PANEL == "1e223c")
	end)
end
