local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Content = require("../tools/factory/content")

local SAMPLE = serde.decode("yaml", fs.readFile("games/kite-rush/spec.yaml"))

return function(t)
	t.test("every committed game stays within its audience tier", function()
		for _, slug in fs.readDir("games") do
			local path = `games/{slug}/spec.yaml`
			if fs.isFile(path) then
				local errors = Content.check(serde.decode("yaml", fs.readFile(path)))
				t.expect(#errors == 0, `{slug}:\n{table.concat(errors, "\n")}`)
			end
		end
	end)

	t.test("words above the tier fail with the field path", function()
		local spec = table.clone(SAMPLE)
		spec.name = "Blood Kites"
		local errors = table.concat(Content.check(spec), "\n")
		t.expect(
			string.find(
				errors,
				'name: "Blood Kites" needs teen ("blood"), game is all-ages',
				1,
				true
			),
			errors
		)
		t.expect(string.find(errors, "trailer.shots[1]", 1, true), "captions are checked too")
		spec.audience = "teen"
		t.expect(#Content.check(spec) == 0, "teen allows it")
		spec.name = "Damn Kites"
		t.expect(string.find(Content.check(spec)[1], "needs mature", 1, true))
		spec.audience = "mature"
		t.expect(#Content.check(spec) == 0)
	end)

	t.test("whole words only, any case; ids and colours are not player text", function()
		t.expect(Content.needs("Skill Shell Hello") == "all-ages", "no partial matches")
		t.expect(select(2, Content.needs("GUN run")) == "gun")
		t.expect(select(1, Content.needs("dead drunk")) == "mature", "the highest need wins")
		local spec = table.clone(SAMPLE)
		spec.slug = "kill-kites"
		spec.promo = { moments = { { kind = "boss-kill" } } }
		t.expect(#Content.check(spec) == 0)
	end)
end
