-- RaceMeshes (#1756): the RaceMeshes store's stubs read nil until a MeshId uploads, and
-- the launch deck seats its bounding-box top on the pad's top.
local R = require("../templates/simulator/src/shared/RaceMeshes")
local roblox = require("@lune/roblox")

local function deck(meshId)
	local model = roblox.Instance.new("Model")
	local mesh = roblox.Instance.new("MeshPart")
	mesh.Name, mesh.MeshId, mesh.Parent = "Deck", meshId, model
	return model, mesh
end

return function(t)
	t.test("ready returns nil for an absent or empty stub, the part once uploaded", function()
		t.expect(R.ready(nil) == nil, "no store, no mesh")
		local model, mesh = deck("")
		t.expect(R.ready(model) == nil, "an empty MeshId stays a stub")
		mesh.MeshId = "rbxassetid://123"
		t.expect(R.ready(model) == mesh, "the first mesh with an id wins")
		t.expect(R.ready(mesh) == mesh, "a bare MeshPart reads too")
	end)

	t.test("rebuild swaps in the engine-scaled mesh and keeps its face", function()
		local rig = roblox.Instance.new("Model")
		local part = roblox.Instance.new("MeshPart")
		part.Name, part.MeshId, part.Size = "Head", "rbxassetid://123", roblox.Vector3.new(2, 3, 4)
		part.CFrame, part.TextureID, part.Transparency =
			roblox.CFrame.new(4, 5, 6), "rbxassetid://tex", 0.2
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow =
			true, false, false, false, false
		part.Parent = rig
		part:AddTag("Pulse")
		part:SetAttribute("speed", 1.3)
		local made = roblox.Instance.new("MeshPart")
		local assets = {
			CreateMeshPartAsync = function(_, content)
				t.expect(content == "content:rbxassetid://123", "the mesh content uri")
				return made
			end,
		}
		local content = {
			fromUri = function(id)
				return "content:" .. id
			end,
		}
		local fresh = R.rebuild(part, assets, content)
		t.expect(fresh == made and fresh.Parent == rig and part.Parent == nil, "swapped")
		t.expect(
			fresh.Size == part.Size
				and fresh.CFrame == part.CFrame
				and fresh.TextureID == "rbxassetid://tex",
			"size, pose and texture kept"
		)
		t.expect(fresh:HasTag("Pulse") and fresh:GetAttribute("speed") == 1.3, "tag and attribute")
	end)

	t.test("a failed rebuild keeps the Rojo part", function()
		local part = roblox.Instance.new("MeshPart")
		part.MeshId = "rbxassetid://123"
		local assets = {
			CreateMeshPartAsync = function()
				error("no asset", 0)
			end,
		}
		t.expect(R.rebuild(part, assets, {
			fromUri = function(id)
				return id
			end,
		}) == part, "the original stays")
	end)

	t.test("seatAt puts the bounding-box top centre on the pad's top centre", function()
		local rbx = { CFrame = roblox.CFrame }
		local bbCf = roblox.CFrame.new(10, 20, 30)
		local bbSize = roblox.Vector3.new(60, 8, 40)
		local padCf = roblox.CFrame.new(-42, 0.5, 0)
		local pivot = R.seatAt(rbx, bbCf, bbSize, padCf, 1)
		-- The bb's top centre was (10,24,30); the pad's top centre is (-42,1,0).
		local top = (pivot * roblox.CFrame.new(0, bbSize.Y / 2, 0)).Position
		t.expect(
			math.abs(top.X + 42) < 1e-6 and math.abs(top.Y - 1) < 1e-6 and math.abs(top.Z) < 1e-6,
			`seated at ({top.X}, {top.Y}, {top.Z})`
		)
	end)
end
