-- ObbyMeshes (#1756): verifies the Blender Sky Obby stage kit deliverables — ObbyKit.blend,
-- all 10 .model.json stubs, all 11 self-contained .fbx exports with embedded palette PNGs,
-- collision choices (Hull on walk surfaces only, Box/CanCollide=false elsewhere), anchor pivot
-- on SwingingKiteTailRope, and default.project.json registration.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local DIR = "games/kite-rush/assets/ObbyMeshes"
local PNG_SIG = "\137PNG\r\n\26\n"

local EXPECTED = {
	QuiltPlatform8x8 = {
		{ name = "QuiltPlatform8x8", fbx = "QuiltPlatform8x8", collide = true, fidelity = "Hull" },
	},
	QuiltPlatform12x12 = {
		{
			name = "QuiltPlatform12x12",
			fbx = "QuiltPlatform12x12",
			collide = true,
			fidelity = "Hull",
		},
	},
	QuiltPlatform20x6 = {
		{
			name = "QuiltPlatform20x6",
			fbx = "QuiltPlatform20x6",
			collide = true,
			fidelity = "Hull",
		},
	},
	ConnectorIsland = {
		{ name = "ConnectorIsland", fbx = "ConnectorIsland", collide = true, fidelity = "Hull" },
	},
	ClothBridge = {
		{ name = "Deck", fbx = "ClothBridgeDeck", collide = true, fidelity = "Hull" },
		{ name = "Rails", fbx = "ClothBridgeRails", collide = false, fidelity = "Box" },
	},
	SpringPad = { { name = "SpringPad", fbx = "SpringPad", collide = true, fidelity = "Hull" } },
	SwingingKiteTailRope = {
		{
			name = "SwingingKiteTailRope",
			fbx = "SwingingKiteTailRope",
			collide = false,
			fidelity = "Box",
		},
	},
	CheckpointBanner = {
		{ name = "CheckpointBanner", fbx = "CheckpointBanner", collide = false, fidelity = "Box" },
	},
	StartArch = { { name = "StartArch", fbx = "StartArch", collide = false, fidelity = "Box" } },
	FinishArch = { { name = "FinishArch", fbx = "FinishArch", collide = false, fidelity = "Box" } },
}

return function(t)
	t.test("ObbyKit.blend, model stubs, collision rules, and embedded FBX textures", function()
		t.expect(fs.isFile(`{DIR}/ObbyKit.blend`), "ObbyKit.blend exists")
		for modelName, parts in EXPECTED do
			local path = `{DIR}/{modelName}.model.json`
			t.expect(fs.isFile(path), `{modelName}.model.json exists`)
			local doc = serde.decode("json", fs.readFile(path))
			t.expect(doc.className == "Model", `{modelName} is a Model`)
			t.expect(#doc.children == #parts, `{modelName} child count`)
			for i, spec in parts do
				local child = doc.children[i]
				local p = child.properties
				t.expect(
					child.name == spec.name and child.className == "MeshPart",
					`{modelName}/{spec.name}`
				)
				t.expect(
					type(p.MeshId) == "string" and type(p.TextureID) == "string",
					`{modelName} ids`
				)
				t.expect(p.Anchored == true, `{modelName}/{spec.name} anchored`)
				t.expect(p.CanCollide == spec.collide, `{modelName}/{spec.name} CanCollide`)
				t.expect(
					p.CollisionFidelity == spec.fidelity,
					`{modelName}/{spec.name} CollisionFidelity`
				)
				t.expect(
					type(p.Size) == "table"
						and #p.Size == 3
						and p.Size[1] > 0
						and p.Size[2] > 0
						and p.Size[3] > 0,
					`{modelName}/{spec.name} positive 3D Size`
				)
				local fbxPath = `{DIR}/{spec.fbx}.fbx`
				t.expect(fs.isFile(fbxPath), `{spec.fbx}.fbx exists`)
				t.expect(
					string.find(fs.readFile(fbxPath), PNG_SIG, 1, true) ~= nil,
					`{spec.fbx}.fbx embeds PNG`
				)
			end
		end
	end)

	t.test(
		"SwingingKiteTailRope pivots at its top anchor and default.project.json wires ObbyMeshes",
		function()
			local rope = serde.decode("json", fs.readFile(`{DIR}/SwingingKiteTailRope.model.json`))
			t.expect(
				rope.properties and rope.properties.WorldPivotData ~= nil,
				"WorldPivotData set"
			)
			t.expect(rope.children[1].properties.PivotOffset ~= nil, "PivotOffset set")
			local proj = serde.decode("json", fs.readFile("games/kite-rush/default.project.json"))
			local obby = proj.tree.ReplicatedStorage.ObbyMeshes
			t.expect(
				obby and obby["$path"] == "assets/ObbyMeshes",
				"default.project.json maps ObbyMeshes"
			)
		end
	)
end
