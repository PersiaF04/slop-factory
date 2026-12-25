local Manifest = require("../tools/factory/art/manifest")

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
end
