-- ChosenMeshes (#1164): the Desert Chosen from tools/blender/chosen. Every R15 part plus its
-- Eyes and Staff ships an FBX with the palette embedded and a stub holding its uploaded MeshId, and
-- the build's mesh check (tools/blender/chosen/stats.json) has each closed and within budget.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local DIR = "games/kite-rush/assets/ChosenMeshes"
local R15 = { "Head", "UpperTorso", "LowerTorso" }
for _, side in { "Left", "Right" } do
	for _, limb in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
		table.insert(R15, side .. limb)
	end
end
table.insert(R15, "Eyes")
table.insert(R15, "Staff")

return function(t)
	t.test("the Desert Chosen ships every R15 part, closed, in budget, uploaded", function()
		local stats = serde.decode("json", fs.readFile("tools/blender/chosen/stats.json"))
		local model = serde.decode("json", fs.readFile(`{DIR}/DesertChosen.model.json`))
		local stubs = {}
		for _, child in model.children do
			stubs[child.name] = child.properties
		end
		for _, name in R15 do
			local s, p = stats[name], stubs[name]
			t.expect(s and p, `{name}: built and stubbed`)
			t.expect(
				s.open_edges == 0 and s.volume > 0 and s.triangles <= s.budget,
				`{name}: closed`
			)
			-- Uploaded 2026-12-30 as group-owned Models; the MeshPart's mesh id is stored here.
			t.expect(
				string.match(p.MeshId, "^rbxassetid://%d+$") ~= nil and not p.CanCollide,
				`{name}: an uploaded MeshId`
			)
			t.expect(
				p.TextureID == "rbxassetid://94895525422094"
					and p.Color
					and p.Color.Color3
					and p.Color.Color3[1] == 1
					and p.Color.Color3[2] == 1
					and p.Color.Color3[3] == 1,
				`{name}: the shared palette, untinted`
			)
			t.expect(
				string.find(fs.readFile(`{DIR}/{name}.fbx`), "\137PNG", 1, true),
				`{name}: palette`
			)
		end
		t.expect(#model.children == #R15, "nothing extra")
		t.expect(stubs.Eyes.Material.Enum == 288, "the eyes glow as Neon")
		t.expect(stubs.Eyes.CFrame.CFrame.position[3] <= -1.4, "the eyes sit proud of the hood")
		t.expect(stubs.Staff.CFrame.CFrame.position[3] <= -0.3, "the staff reads from the front")
	end)
end
