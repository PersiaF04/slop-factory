-- Loading (#1165, #1427): the ReplicatedFirst paper-craft screen — preload targets, progress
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

	t.test("advance only rises and stays inside 0..1", function()
		t.expect(Loading.advance(0, 0.4) == 0.4)
		t.expect(Loading.advance(0.6, 0.3) == 0.6, "never moves backwards")
		t.expect(Loading.advance(0.2, 1.5) == 1, "clamps a fraction past full")
		t.expect(Loading.advance(-1, -2) == 0, "clamps below empty")
	end)

	t.test("targets are the instances carrying content, deduped, grouped by folder", function()
		local pets = meshFolder("PetMeshes", {
			{ "rbxassetid://11", "rbxassetid://21" },
			{ "rbxassetid://12", "rbxassetid://21" },
			{ "rbxassetid://11", "rbxassetid://21" },
		})
		local eggs = meshFolder("EggMeshes", { { "rbxassetid://13", "rbxassetid://23" } })
		local decal = roblox.Instance.new("Decal")
		decal.Texture = "rbxassetid://31"
		decal.Parent = eggs:FindFirstChild("pet1")
		local list = Loading.targets({ pets, eggs })
		t.expect(#list == 4, `a repeat of seen ids is left out ({#list})`)
		t.expect(list[1].instance == pets.pet1.Body and list[1].group == "PetMeshes", "first seen")
		t.expect(list[2].instance == pets.pet2.Body, "a new mesh with a seen texture still counts")
		local decals = 0
		for i, target in list do
			t.expect(typeof(target.instance) == "Instance", "never a bare id string")
			if i > 2 then
				t.expect(target.group == "EggMeshes", "the egg's folder names its group")
			end
			decals += if target.instance == decal then 1 else 0
		end
		t.expect(decals == 1, "a decal preloads as its own instance")
	end)

	t.test("status names the percent and the group, and reads Ready at full", function()
		t.expect(Loading.status(0) == "0%", "no group yet")
		t.expect(
			Loading.status(0.426, "PetMeshes") == "42%  ·  Critters",
			Loading.status(0.426, "PetMeshes")
		)
		t.expect(Loading.status(0.5, "Props") == "50%  ·  Props", "an unnamed folder shows as is")
		t.expect(Loading.status(1, "KiteMeshes") == Loading.TEXT.done)
		t.expect(Loading.status(2) == Loading.TEXT.done, "clamped past full")
	end)

	t.test("tipIndex holds each tip for TIP_SECONDS and wraps", function()
		local hold = Loading.TIP_SECONDS
		t.expect(Loading.tipIndex(0, 4) == 1)
		t.expect(Loading.tipIndex(hold - 0.01, 4) == 1, "held until its time is up")
		t.expect(Loading.tipIndex(hold, 4) == 2)
		t.expect(Loading.tipIndex(hold * 4, 4) == 1, "wraps after the last")
		t.expect(Loading.tipIndex(hold * 9.5, 4) == 2, "a long stall lands on the right tip")
		t.expect(Loading.tipIndex(-3, 4) == 1 and Loading.tipIndex(5, 0) == 1, "never out of range")
	end)

	t.test("build returns the paper card with title, bar, kite and hidden skip", function()
		local s = Loading.build(roblox, "Kite Rush", Loading.TIPS[1])
		t.expect(s.gui.Name == "LoadingScreen" and s.gui.IgnoreGuiInset, "full-bleed screen")
		t.expect(s.card.Title.Text == "Kite Rush", "the spec's name")
		t.expect(s.tip.Text == Loading.TIPS[1], "a rotating tip")
		t.expect(s.kite.Parent == s.fill.Parent and s.kite.Rotation == 45, "the kite rides the bar")
		t.expect(s.skip.Visible == false, "skip waits for its timer")
		t.expect(s.skip.Text == Loading.TEXT.skip, "skip's word comes from TEXT")
		t.expect(s.status.Text == "0%" and s.status.TextSize >= 14, "status line, phone-legible")
		t.expect(s.card:FindFirstChildOfClass("UIStroke") ~= nil, "ink outline")
	end)
end
