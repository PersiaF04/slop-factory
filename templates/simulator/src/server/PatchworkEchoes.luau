--!strict
-- Patchwork echoes (#1311): the worlds that live in other places, stitched into the fused ring
-- as patches of their own while the event runs. A slab of the Endless Dune-Cloud's sand, a
-- plate of moon rock, and a puff of the AFK cloud island, each a walkable disc with one tall
-- landmark so it reads across the whole quilt. They stay streamed in (Persistent) and are
-- small. Patchwork.plan rings them in after the islands; `build` raises one at its spot.
local CloudMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CloudMeshes)
	else require("../shared/CloudMeshes")

local Echoes = {}

Echoes.THICK = 6 -- studs: each disc's depth
-- Each echo: its kind, radius, disc look and pieces (name, size, offset from the disc's top
-- middle, colour, material, shape); the one named "Landmark" stands tallest.
local function piece(name: string, size, at, colour, material: string, shape: string)
	return { name = name, size = size, at = at, colour = colour, material = material, shape = shape }
end
local SAND, DUNE, STONE = { 226, 196, 140 }, { 214, 180, 120 }, { 190, 150, 100 }
local MOON, CRATER, ICE = { 168, 170, 182 }, { 120, 122, 136 }, { 170, 220, 255 }
local CLOUD, WOOD, GLOW = { 250, 250, 255 }, { 140, 104, 72 }, { 255, 214, 140 }
Echoes.KINDS = {
	{
		kind = "Dune",
		radius = 90,
		top = { colour = SAND, material = "Sand" },
		pieces = {
			piece("Ridge", { 70, 10, 22 }, { -20, 2, 30 }, DUNE, "Sand", "Ball"),
			piece("Ridge", { 56, 8, 18 }, { 30, 2, -24 }, DUNE, "Sand", "Ball"),
			piece("Landmark", { 9, 64, 9 }, { 40, 31, 30 }, STONE, "Sandstone", "Block"),
		},
	},
	{
		kind = "Moon",
		radius = 90,
		top = { colour = MOON, material = "Slate" },
		pieces = {
			piece("Crater", { 1, 34, 34 }, { -28, 0.3, 20 }, CRATER, "Slate", "Cylinder"),
			piece("Crater", { 1, 22, 22 }, { 30, 0.3, -30 }, CRATER, "Slate", "Cylinder"),
			piece("Landmark", { 7, 58, 7 }, { 36, 28, 26 }, ICE, "Glass", "Block"),
		},
	},
	{
		kind = "Cloud",
		radius = 80,
		top = { colour = CLOUD, material = "SmoothPlastic" },
		pieces = {
			piece("Puff", { 30, 20, 30 }, { -50, 4, 30 }, CLOUD, "SmoothPlastic", "Ball"),
			piece("Puff", { 26, 18, 26 }, { 46, 4, -40 }, CLOUD, "SmoothPlastic", "Ball"),
			piece("Post", { 3, 40, 3 }, { 30, 20, 34 }, WOOD, "Wood", "Block"),
			piece("Landmark", { 5, 5, 5 }, { 30, 42, 34 }, GLOW, "Neon", "Ball"), -- a lantern
		},
	},
}

-- An echo's walkable ground as the quilt's probe: its disc, `level` on top, about `at`.
function Echoes.ground(at: { x: number, z: number }, radius: number, level: number)
	return function(x: number, z: number): number?
		return if (x - at.x) ^ 2 + (z - at.z) ^ 2 <= radius * radius then level else nil
	end
end

-- Raises one echo: `look` from KINDS, `at` its disc's top middle. Returns its model.
function Echoes.build(look: any, at: { x: number, y: number, z: number }, rbx: any, into: any): any
	local v, cf, M = rbx.Vector3.new, rbx.CFrame.new, rbx.Enum.Material
	local model = rbx.Instance.new("Model")
	model.Name, model.ModelStreamingMode = `Echo{look.kind}`, rbx.Enum.ModelStreamingMode.Persistent
	model:SetAttribute("kind", look.kind)
	model:AddTag("PatchworkEcho")
	local top = cf(at.x, at.y, at.z)
	local flat = rbx.CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X: lay it down
	local function part(
		name: string,
		size: any,
		there: any,
		c: { number },
		m: string,
		shape: string
	)
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, there
		p.Shape, p.Material = (rbx.Enum.PartType :: any)[shape], (M :: any)[m]
		p.Color, p.Parent = rbx.Color3.fromRGB(c[1], c[2], c[3]), model
		return p
	end
	local d = look.radius * 2
	local disc = top * cf(0, -Echoes.THICK / 2, 0) * flat
	part("Disc", v(Echoes.THICK, d, d), disc, look.top.colour, look.top.material, "Cylinder")
	for _, each in look.pieces do
		local s, o = each.size, each.at
		local there = top * cf(o[1], o[2], o[3]) * (if each.shape == "Cylinder" then flat else cf())
		local p =
			part(each.name, v(s[1], s[2], s[3]), there, each.colour, each.material, each.shape)
		p.CastShadow, p.Transparency =
			each.name == "Landmark", if each.material == "Glass" then 0.2 else 0
		if each.name == "Puff" then
			CloudMeshes.swap(p, "medium")
		end
	end
	model.WorldPivot = top
	model.Parent = into
	return model
end

return Echoes
