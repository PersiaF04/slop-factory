local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Localization = require("../tools/factory/localization")

local SPEC = {
	name = "Moonpetal Patch",
	slug = "moonpetal-patch",
	seeds = { { id = "glowbean", name = "Glowbean" }, { id = "dewmelon", name = "Dewmelon" } },
	monetization = { passes = { { id = 1, name = "Big Garden" } }, products = {} },
	shop = { name = 'Seeds, Tools & "More"' },
}

return function(t)
	t.test("collects every name once, sorted, and never ids or slugs", function()
		local sources = Localization.sources(SPEC)
		t.expect(
			table.concat(sources, "|")
				== 'Big Garden|Dewmelon|Glowbean|Moonpetal Patch|Seeds, Tools & "More"'
		)
	end)

	t.test("writes Roblox's LocalizationTable CSV with overrides per locale", function()
		local spec = table.clone(SPEC)
		spec.translations = { Glowbean = { es = "Frijol brillante", ["pt-BR"] = "Feijão" } }
		local csv, errors = Localization.csv(spec)
		t.expect(#errors == 0, table.concat(errors, "\n"))
		local lines = string.split(csv, "\n")
		t.expect(lines[1] == "Key,Source,Context,Example,es,pt-BR")
		t.expect(lines[4] == ",Glowbean,,,Frijol brillante,Feijão")
		t.expect(lines[3] == ",Dewmelon,,,,", "no override: left to auto-translate")
		t.expect(lines[6] == ',"Seeds, Tools & ""More""",,,,', "commas and quotes escaped")
		t.expect(#Localization.sources(spec) == 5, "override text is never a source")
	end)

	t.test("overrides for unknown strings or bad locales are errors", function()
		local spec = table.clone(SPEC)
		spec.translations = { Glowben = { es = "x" }, Dewmelon = { spanish = "y" } }
		local _, errors = Localization.csv(spec)
		t.expect(#errors == 2)
		t.expect(errors[1] == "translations.Dewmelon.spanish: not a locale like es or pt-BR")
		t.expect(errors[2] == "translations.Glowben: not a player-facing string in this spec")
	end)

	t.test("every committed game yields a table with its own name", function()
		for _, slug in fs.readDir("games") do
			local path = `games/{slug}/spec.yaml`
			if fs.isFile(path) then
				local spec = serde.decode("yaml", fs.readFile(path))
				local csv, errors = Localization.csv(spec)
				t.expect(#errors == 0 and string.find(csv, `\n,{spec.name},`, 1, true), slug)
			end
		end
	end)
end
