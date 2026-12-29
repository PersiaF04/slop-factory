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
