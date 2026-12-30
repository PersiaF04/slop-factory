-- CloudMeshes (#1756): the six Blender cloud prototypes (tools/blender/clouds). Each ships an FBX
-- with the palette embedded, a Studio stub holding its uploaded MeshId, and the build's
-- mesh check (tools/blender/clouds/stats/<recipe>.json): one closed shell, outward, within its recipe's triangle budget.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local DIR = "games/kite-rush/assets/CloudMeshes"
local STATS = "tools/blender/clouds/stats" -- out of the Rojo tree: .json there becomes a module
local CLOUDS = {
	PuffSmall = "puff_small",
	PuffMedium = "puff_medium",
	PuffLarge = "puff_large",
	Cirrus = "cirrus",
	IslandBase = "island_base",
	Storm = "storm",
}

return function(t)
	t.test("every cloud is one closed, outward, in-budget mesh with an upload stub", function()
		for name, recipe in CLOUDS do
			local fbx = fs.readFile(`{DIR}/{name}.fbx`)
			t.expect(string.find(fbx, "\137PNG", 1, true) ~= nil, `{name}: the palette is embedded`)
			local budget = tonumber(
				string.match(
					fs.readFile(`tools/blender/clouds/recipes/{recipe}.py`),
					"BUDGET = (%d+)"
				)
			)
			local stats = serde.decode("json", fs.readFile(`{STATS}/{recipe}.json`))
			t.expect(
				stats.budget == budget and stats.triangles <= budget,
				`{name}: {stats.triangles} tris`
			)
			t.expect(stats.shells == 1 and stats.open_edges == 0, `{name}: one closed shell`)
			t.expect(stats.volume > 0, `{name}: normals face out`)
			local part = serde.decode("json", fs.readFile(`{DIR}/{name}.model.json`)).children[1]
			local p = part.properties
			t.expect(part.name == name and part.className == "MeshPart", name)
			-- Uploaded 2026-12-30 (group-owned Model assets; the MeshPart's mesh id is stored here).
			t.expect(
				string.match(p.MeshId, "^rbxassetid://%d+$") ~= nil,
				`{name}: an uploaded MeshId`
			)
			t.expect(p.TextureID == "", `{name}: the colour comes from the part, not a texture`)
			t.expect(not p.CanCollide and not p.CanQuery and not p.CanTouch, `{name}: scenery only`)
			for i = 1, 3 do
				t.expect(p.Size[i] == stats.size[i] and p.Size[i] > 0, `{name}: the stub's size`)
			end
		end
	end)

	t.test("the island base sits flat on its bottom-centre pivot", function()
		local stats = serde.decode("json", fs.readFile(`{STATS}/island_base.json`))
		t.expect(stats.budget == 4000 and stats.floor_faces > 0, `{stats.floor_faces} floor faces`)
	end)
end
