-- Palette gate (#158): every theme in a game spec or template config keeps HUD text at
-- WCAG 4.5:1 or better on its primary and accent colours.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Contrast = require("../packages/framework/src/Contrast")

return function(t)
	t.test("contrast maths matches WCAG", function()
		t.expect(math.abs(Contrast.ratio("#000000", "#ffffff") - 21) < 1e-9)
		t.expect(Contrast.ratio("#777777", "#777777") == 1)
		t.expect(math.abs(Contrast.ratio("#ffffff", "#767676") - 4.54) < 0.01, "WCAG grey")
		t.expect(
			Contrast.textOn("#ffd43b") == "#000000" and Contrast.textOn("#1c1c80") == "#ffffff"
		)
	end)

	t.test("check names the failing field", function()
		t.expect(#Contrast.check({ primary = "#4c6ef5", accent = "#ffd43b" }) == 0)
		local low = Contrast.check({ primary = "#4c6ef5", accent = "#ffd43b", text = "#ffffff" })
		t.expect(
			#low == 2 and low[1] == "theme.primary: text contrast 4.32:1 is under 4.5:1",
			low[1]
		)
		t.expect(string.find(low[2], "theme.accent: text contrast 1.", 1, true), low[2])
		t.expect(
			Contrast.check({ primary = "blue", accent = "#ffd43b" })[1]
				== "theme.primary: not a #rrggbb colour"
		)
	end)

	t.test("every game and template theme is readable", function()
		local themes = {}
		for _, slug in fs.readDir("games") do
			local spec = `games/{slug}/spec.yaml`
			if fs.isFile(spec) then
				themes[spec] = serde.decode("yaml", fs.readFile(spec)).theme
			end
		end
		for _, template in fs.readDir("templates") do
			local config = `templates/{template}/src/shared/Config`
			if fs.isFile(`{config}.luau`) then
				themes[config] = (require(`../{config}`) :: any).theme
			end
		end
		t.expect(next(themes) ~= nil, "found themes")
		for path, theme in themes do
			if theme then
				local problems = Contrast.check(theme)
				t.expect(#problems == 0, `{path}: {table.concat(problems, "; ")}`)
			end
		end
	end)
end
