-- Loading (#1165): the ReplicatedFirst paper-craft screen — pure asset list, progress
-- maths and the built card, all under the Lune roblox fake.
local roblox = require("@lune/roblox")
local Loading = require("../templates/simulator/src/first/Loading")

local function meshFolder(name: string, ids: any): any
	local folder = roblox.Instance.new("Folder")
	folder.Name = name
	for i, pair in ids do
		local model = roblox.Instance.new("Model")
		model.Name = `pet{i}`
		local body = roblox.Instance.new("MeshPart")
		body.Name = "Body"
		body.MeshId, body.TextureID = pair[1], pair[2]
		body.Parent = model
		model.Parent = folder
	end
	return folder
end

return function(t)
	t.test("progress clamps the fraction and a zero total reads done", function()
		t.expect(Loading.progress(0, 10) == 0)
		t.expect(Loading.progress(4, 10) == 0.4)
		t.expect(Loading.progress(12, 10) == 1, "caps at full")
		t.expect(Loading.progress(0, 0) == 1, "nothing to load is loaded")
	end)

	t.test("ids collects every mesh and texture id, deduped, in order", function()
		local pets = meshFolder("PetMeshes", {
			{ "rbxassetid://11", "rbxassetid://21" },
			{ "rbxassetid://12", "rbxassetid://21" },
		})
		local eggs = meshFolder("EggMeshes", { { "rbxassetid://13", "rbxassetid://23" } })
		local ids = Loading.ids({ pets, eggs })
		t.expect(
			#ids == 5
				and ids[1] == "rbxassetid://11"
				and ids[2] == "rbxassetid://21"
				and ids[3] == "rbxassetid://12",
			`deduped order ({table.concat(ids, ",")})`
		)
		t.expect(table.find(ids, "rbxassetid://13") ~= nil, "the egg's mesh rides too")
	end)

	t.test("build returns the paper card with title, bar, kite and hidden skip", function()
		local s = Loading.build(roblox, "Kite Rush", Loading.TIPS[1])
		t.expect(s.gui.Name == "LoadingScreen" and s.gui.IgnoreGuiInset, "full-bleed screen")
		t.expect(s.card.Title.Text == "Kite Rush", "the spec's name")
		t.expect(s.tip.Text == Loading.TIPS[1], "a rotating tip")
		t.expect(s.kite.Parent == s.fill.Parent and s.kite.Rotation == 45, "the kite rides the bar")
		t.expect(s.skip.Visible == false, "skip waits for its timer")
		t.expect(s.card:FindFirstChildOfClass("UIStroke") ~= nil, "ink outline")
	end)
end
