--!strict
-- Sky depth (#1168): rings of distant floating islands and drifting clouds (DriftCloud, for the
-- client's Animator) round a hand-built map, a middle distance and a far one. The far islands are
-- tiny, so they stay streamed in (Persistent) and a phone sees them past its streaming radius;
-- the map's big islands ask for a SLIM stand-in instead. `plan` is pure and seeded (Lune specs).
local CloudMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CloudMeshes)
	else require("../shared/CloudMeshes")

local SkyDepth = {}

-- Distant islands: one ring per layer, studs out from the map's middle, height and size ranges.
SkyDepth.LAYERS = {
	{ count = 6, out = { 3600, 4400 }, y = { 150, 450 }, radius = { 60, 110 } },
	{ count = 8, out = { 6000, 7200 }, y = { 300, 800 }, radius = { 140, 240 } },
}
SkyDepth.CLOUDS = 24
-- Where clouds start; inside the Kite Rush Animator's drift bounds, below the highest islands.
SkyDepth.CLOUD_BOX = { min = { -3800, 60, -2800 }, max = { 3800, 700, 4300 } }
SkyDepth.GRASS, SkyDepth.ROCK = { 120, 196, 104 }, { 120, 108, 102 }
SkyDepth.CLOUD = { 250, 250, 255 }

export type Island = { x: number, y: number, z: number, radius: number, layer: number }
export type Cloud = { x: number, y: number, z: number, size: number }

function SkyDepth.plan(
	centre: { x: number, z: number },
	random: () -> number
): { islands: { Island }, clouds: { Cloud } }
	local function between(range: { number }): number
		return range[1] + (range[2] - range[1]) * random()
	end
	local islands, clouds = {}, {}
	for l, layer in SkyDepth.LAYERS do
		local spin = random() * 2 * math.pi
		for k = 1, layer.count do
			local angle = spin + (k + (random() - 0.5) * 0.6) * 2 * math.pi / layer.count
			local out = between(layer.out)
			table.insert(islands, {
				x = centre.x + math.cos(angle) * out,
				y = between(layer.y),
				z = centre.z + math.sin(angle) * out,
				radius = between(layer.radius),
				layer = l,
			})
		end
	end
	local low, high = SkyDepth.CLOUD_BOX.min, SkyDepth.CLOUD_BOX.max
	for _ = 1, SkyDepth.CLOUDS do
		local at = {}
		for axis = 1, 3 do
			at[axis] = low[axis] + (high[axis] - low[axis]) * random()
		end
		table.insert(clouds, { x = at[1], y = at[2], z = at[3], size = 30 + 40 * random() })
	end
	return { islands = islands, clouds = clouds }
end

-- Builds the plan as Workspace.SkyDepth (FarIslands, Clouds) and returns the folder.
function SkyDepth.build(plan: any, rbx: any, parent: any): any
	local v, cf = rbx.Vector3.new, rbx.CFrame
	local function part(into: any, name: string, size: any, at: any, rgb: { number }): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		p.Parent = into
		return p
	end
	local root, far, sky =
		rbx.Instance.new("Folder"), rbx.Instance.new("Folder"), rbx.Instance.new("Folder")
	root.Name, far.Name, sky.Name, root.Parent, far.Parent, sky.Parent =
		"SkyDepth", "FarIslands", "Clouds", parent, root, root
	local upright = cf.Angles(0, 0, math.pi / 2) -- a cylinder lies on its X axis
	for i, island in plan.islands do
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = `FarIsland_{i}`, far
		m.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
		local r, top = island.radius, cf.new(island.x, island.y, island.z)
		part(m, "Grass", v(r * 0.12, r * 2, r * 2), top * upright, SkyDepth.GRASS)
		for k, share in { 0.85, 0.6, 0.3 } do -- the rock tapering underneath
			local at = top * cf.new(0, -r * 0.18 * k, 0) * upright
			local rock =
				part(m, "Rock", v(r * 0.22, r * 2 * share, r * 2 * share), at, SkyDepth.ROCK)
			rock.Material = rbx.Enum.Material.Slate
		end
	end
	for _, cloud in plan.clouds do -- three puffs, each drifting on the client's wind
		local s, at = cloud.size, cf.new(cloud.x, cloud.y, cloud.z)
		for i, puff in { { 0, 1 }, { -0.55, 0.7 }, { 0.6, 0.6 } } do
			local size, place = v(1, 1, 1) * s * puff[2], at * cf.new(s * puff[1], 0, 0)
			local ball = part(sky, "Cloud", size, place, SkyDepth.CLOUD)
			ball.Shape, ball.Transparency = rbx.Enum.PartType.Ball, 0.1
			ball:AddTag("DriftCloud")
			if i == 1 and CloudMeshes.swap(ball, "large", s * 2.4) ~= ball then
				break -- one Blender heap stands for all three puffs
			end
		end
	end
	return root
end

-- A model's far stand-in: SLIM where the engine has it, else a streaming mesh; Atomic so a
-- far island's parts always arrive together (#1569 cutscene leg). A build that won't let
-- scripts set the LOD leaves the model as it was.
function SkyDepth.standIn(model: any, rbx: any)
	model.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Atomic
	local lod = rbx.Enum.ModelLevelOfDetail
	if not pcall(function()
		model.LevelOfDetail = (lod :: any).SLIM
	end) then
		pcall(function()
			model.LevelOfDetail = lod.StreamingMesh
		end)
	end
end

-- Dresses one hand-built map's sky, centred on its islands and seeded from the game's slug, and
-- keeps its far models in view: stand-ins for its islands and outer islets, and its small
-- horizon islands streamed in for good.
function SkyDepth.dress(map: any, rbx: any, MapKit: any, slug: string, parent: any): any
	local sum, count = rbx.Vector3.zero, 0
	for _, island in map.Zones:GetChildren() do
		if island:IsA("Model") then
			sum, count = sum + island.WorldPivot.Position, count + 1
			SkyDepth.standIn(island, rbx)
		end
	end
	local exploration, sky = map:FindFirstChild("Exploration"), map:FindFirstChild("Sky")
	local outer = exploration and exploration:FindFirstChild("OuterIslands")
	for _, islet in if outer then outer:GetChildren() else {} do
		if islet:IsA("Model") then
			SkyDepth.standIn(islet, rbx)
		end
	end
	local horizon = sky and sky:FindFirstChild("HorizonIslands")
	for _, far in if horizon then horizon:GetChildren() else {} do
		if far:IsA("Model") then
			far.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
		end
	end
	local middle = if count > 0 then sum / count else sum
	local random = MapKit.random(MapKit.seed(`{slug}/sky`))
	return SkyDepth.build(SkyDepth.plan({ x = middle.X, z = middle.Z }, random), rbx, parent)
end

return SkyDepth
