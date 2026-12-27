--!strict
-- Sky depth (#1168): rings of distant floating islands and drifting clouds (DriftCloud, for the
-- client's Animator) round a hand-built map, a middle distance and a far one. The far islands are
-- tiny, so they stay streamed in (Persistent) and a phone sees them past its streaming radius.
-- `plan` is pure and seeded (Lune specs).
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
		for _, puff in { { 0, 1 }, { -0.55, 0.7 }, { 0.6, 0.6 } } do
			local size, place = v(1, 1, 1) * s * puff[2], at * cf.new(s * puff[1], 0, 0)
			local ball = part(sky, "Cloud", size, place, SkyDepth.CLOUD)
			ball.Shape, ball.Transparency = rbx.Enum.PartType.Ball, 0.1
			ball:AddTag("DriftCloud")
		end
	end
	return root
end

return SkyDepth
