-- CloudMeshes.swap (#1756): a Ball cloud stays a Ball until its Blender stub carries a MeshId,
-- then the mesh takes its place, name, tags, colour and flags, scaled to the asked width.
local roblox = require("@lune/roblox")
local CloudMeshes = require("../templates/simulator/src/shared/CloudMeshes")
local SkyDepth = require("../templates/simulator/src/server/SkyDepth")
local MapKit = require("../packages/framework/src/MapKit")

local function store(meshId: string): any
	local folder = roblox.Instance.new("Folder")
	for _, name in CloudMeshes.KINDS do
		local model = roblox.Instance.new("Model")
		model.Name, model.Parent = name, folder
		local mesh = roblox.Instance.new("MeshPart")
		mesh.Name, mesh.Size, mesh.Parent = name, roblox.Vector3.new(20, 8, 12), model
		mesh.MeshId = meshId
	end
	return folder
end

local function ball(parent: any): any
	local b = roblox.Instance.new("Part")
	b.Name, b.Shape, b.Size = "Cloud", roblox.Enum.PartType.Ball, roblox.Vector3.new(10, 10, 10)
	b.CFrame, b.Color = roblox.CFrame.new(5, 60, -3), roblox.Color3.fromRGB(250, 250, 255)
	b.CanCollide, b.Transparency, b.Parent = false, 0.1, parent
	b:AddTag("DriftCloud")
	return b
end

return function(t)
	local real = CloudMeshes.store
	t.test("before the upload the ball stays; after it, the mesh stands in its place", function()
		local sky = roblox.Instance.new("Folder")
		CloudMeshes.store = function()
			return store("")
		end
		local b = ball(sky)
		t.expect(CloudMeshes.swap(b, "large", 30) == b and b.Parent == sky, "an empty stub")
		CloudMeshes.store = function()
			return store("rbxassetid://1")
		end
		local was = b.CFrame
		local cloud = CloudMeshes.swap(b, "large", 30)
		CloudMeshes.store = real
		t.expect(
			cloud:IsA("MeshPart") and cloud.Parent == sky and #sky:GetChildren() == 1,
			"swapped"
		)
		t.expect(cloud.Name == "Cloud" and cloud:HasTag("DriftCloud"), "name and drift tag kept")
		t.expect(
			cloud.CFrame == was and cloud.Color == roblox.Color3.fromRGB(250, 250, 255),
			"same place and colour"
		)
		t.expect(cloud.Size.X == 30 and cloud.Size.Y == 12 and not cloud.CanCollide, "scaled")
		t.expect(cloud.Transparency > 0.09 and cloud.Anchored, "the ball's look and anchoring")
		-- A puff players walk round keeps its ball as the collider (#2177 review): the
		-- mesh's Box collision would block the empty corners round its silhouette.
		CloudMeshes.store = function()
			return store("rbxassetid://1")
		end
		local solid = ball(sky)
		solid.CanCollide = true
		local puff = CloudMeshes.swap(solid, "small", 12)
		CloudMeshes.store = real
		t.expect(not puff.CanCollide and not puff.CanQuery, "the mesh never collides")
		t.expect(solid.Parent == sky and solid.CanCollide and solid.Transparency == 1, "collider")
		t.expect(not solid:HasTag("DriftCloud") and puff:HasTag("DriftCloud"), "tags move")
		-- The kept ball fits the mesh (#2177 review): 20x8x12 scaled to 12 wide is 4.8 tall, so
		-- the round collider is 4.8 across and its top meets the cloud's, never air above it.
		t.expect(math.abs(solid.Size.Y - puff.Size.Y) < 1e-3, `collider {solid.Size.Y}`)
		t.expect(solid.Size.X <= puff.Size.X and solid.CFrame == puff.CFrame, "inside the cloud")
	end)

	t.test("SkyDepth: one Blender heap per cloud once uploaded, three balls before", function()
		local plan = SkyDepth.plan({ x = 0, z = 0 }, MapKit.random(9))
		local function count(root: any): (number, number)
			local meshes, balls = 0, 0
			for _, c in root.Clouds:GetChildren() do
				meshes += if c:IsA("MeshPart") then 1 else 0
				balls += if c:IsA("Part") then 1 else 0
			end
			return meshes, balls
		end
		local meshes, balls = count(SkyDepth.build(plan, roblox, roblox.Instance.new("Folder")))
		t.expect(meshes == 0 and balls == 3 * #plan.clouds, `{balls} balls before the upload`)
		CloudMeshes.store = function()
			return store("rbxassetid://1")
		end
		local ok, root = pcall(SkyDepth.build, plan, roblox, roblox.Instance.new("Folder"))
		CloudMeshes.store = real
		t.expect(ok, tostring(root))
		meshes, balls = count(root)
		t.expect(meshes == #plan.clouds and balls == 0, `{meshes} heaps, {balls} balls`)
	end)
end
