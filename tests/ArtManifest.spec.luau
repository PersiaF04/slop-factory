local fs = require("@lune/fs")
local Cli = require("../tools/factory/cli")
local Manifest = require("../tools/factory/art/manifest")
local Spec = require("../tools/factory/spec")

local SPEC = {
	collection = { collectibles = { { id = "pebble_flinger" }, { id = "frost_fern" } } },
	enemies = { { id = "slug" } },
}
local GOOD = [[
models:
  - { id: pebble_flinger, file: pebble_flinger.fbx, scale: 1, colours: ["#8d6e63", "#ffd54f"] }
  - { id: slug, file: slug-v2.fbx, scale: 0.8 }
]]

return function(t)
	t.test("art manifests list models for the spec's collectibles and enemies", function()
		local models, errors = Manifest.parse(GOOD, SPEC)
		t.expect(models and #models == 2 and models[2].scale == 0.8, table.concat(errors, "\n"))
		t.expect(Manifest.modelIds({ name = "obby" }).slug == nil, "specs without models are fine")
	end)

	t.test("bad manifests fail with the field name", function()
		for _, case in
			{
				{ "id: slug,", "id: dragon,", "models[2].id: unknown collectible or enemy dragon" },
				{ "id: slug,", "id: pebble_flinger,", "models[2].id: duplicate pebble_flinger" },
				{ "slug%-v2%.fbx", "../slug.fbx", "models[2].file: must be a .fbx" },
				{ "slug%-v2%.fbx", "slug.obj", "models[2].file: must be a .fbx" },
				{ "scale: 0.8", "scale: 0", "models[2].scale: must be > 0" },
				{ '"#ffd54f"', '"gold"', "models[1].colours[2]: must be #rrggbb" },
				{ "models:", "meshes:", "(root): expected a models list" },
			}
		do
			local _, errors = Manifest.parse((string.gsub(GOOD, case[1], case[2], 1)), SPEC)
			t.expect(
				string.find(table.concat(errors, "\n"), case[3], 1, true),
				`{case[2]} -> {table.concat(errors, "; ")}`
			)
		end
		t.expect(
			select(2, Manifest.parse("models: [", SPEC))[1] == "(root): expected a models list"
		)
	end)

	t.test("art --init parses; other extra arguments are refused", function()
		local cmd = Cli.parse({ "art", "grow", "games/moss/spec.yaml", "--init" })
		t.expect(cmd and cmd.init and cmd.template == "grow")
		t.expect(not (Cli.parse({ "art", "grow", "games/moss/spec.yaml" }) :: any).init)
		t.expect(Cli.parse({ "new", "grow", "games/moss/spec.yaml", "--init" }) == nil)
		t.expect(Cli.parse({ "art", "grow", "games/moss/spec.yaml", "--force" }) == nil)
	end)

	t.test("the starter manifest lists every model slot and validates", function()
		local text = Manifest.starter({
			name = "Demo",
			collection = SPEC.collection,
			enemies = SPEC.enemies,
		})
		local models, errors = Manifest.parse(text, SPEC)
		t.expect(models and #models == 3, table.concat(errors, "\n"))
		t.expect(models[1].id == "frost_fern" and models[1].file == "frost_fern.fbx", "sorted ids")
		local none = Manifest.starter({ name = "Climb" })
		t.expect(string.find(none, "placeholder blocks", 1, true) and Manifest.parse(none, {}))
	end)

	-- Every sample game gets a starter that lists exactly its template's slots.
	for _, slug in fs.readDir("games") do
		local path = `games/{slug}/spec.yaml`
		if fs.isFile(path) then
			t.test(`{slug}: the starter art.yaml covers every model slot`, function()
				local text = fs.readFile(path)
				local spec = Spec.parse(text, string.match(text, "\ntemplate:%s*([%w_]+)"))
				local models = Manifest.parse(Manifest.starter(spec), spec)
				local slots = 0
				for _ in Manifest.modelIds(spec) do
					slots += 1
				end
				t.expect(models and #models == slots, `{slug}: {slots} slots`)
			end)
		end
	end
end
