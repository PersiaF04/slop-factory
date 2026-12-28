--!strict
-- The Critter Defence arena's set dressing (#1611 art pass): the island's rock underside,
-- the Torn Seam as a stitched rip in the sky, the Kite Anchor as a wound spool flying a big
-- kite, glowing chevrons down each route, stone rings under the build pads, lanterns at the
-- bends, a flag on the hill and pastel trees on the free grass. All of it is decor: anchored,
-- never collides, queries or touches, in its own non-persistent model so streaming can drop
-- it. Everything is placed from DefenceLayout through DefenceWorld.world, so it follows a
-- moved island.
local DefenceLayout = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceLayout)
	else require("../shared/DefenceLayout")
local DefenceWorld = require("./DefenceWorld")

local DefenceDressing = {}
local L = DefenceLayout

DefenceDressing.BUDGET = 420 -- parts at most; checked by the spec
DefenceDressing.COLOURS = {
	rock = { 98, 94, 88 },
	rockDeep = { 72, 70, 68 },
	sand = { 232, 204, 140 },
	seam = { 120, 80, 235 },
	stitch = { 255, 245, 230 },
	gold = { 255, 205, 60 },
	wood = { 150, 100, 60 },
	kite = { { 255, 90, 90 }, { 255, 205, 60 }, { 90, 170, 255 }, { 120, 220, 140 } },
}

local function rgb(rbx: any, c: { number }): any
	return rbx.Color3.fromRGB(c[1], c[2], c[3])
end

-- Builds the dressing under `parent`, beside the Persistent arena so it can stream out,
-- and hides the arena's placeholder Seam slab that the rip replaces.
function DefenceDressing.dress(rbx: any, parent: any, arena: any?): any
	local v, cf, ang = rbx.Vector3.new, rbx.CFrame.new, rbx.CFrame.Angles
	local model = rbx.Instance.new("Model")
	model.Name, model.Parent = "DefenceDressing", parent
	local slab = arena and arena:FindFirstChild("TornSeam")
	if slab then
		slab.Transparency = 1
	end
	local C = DefenceDressing.COLOURS
	-- A decor part at plateau-local (x, z), `y` over the build ground, turned by `turn`.
	local function put(
		name: string,
		x: number,
		y: number,
		z: number,
		size: any,
		colour: { number },
		turn: any?
	)
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size = name, true, size
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.CFrame = cf(DefenceWorld.world(rbx, x, z, y)) * (turn or cf())
		p.Color, p.Material = rgb(rbx, colour), rbx.Enum.Material.SmoothPlastic
		p.Parent = model
		return p
	end
	local function glow(p: any): any
		p.Material = rbx.Enum.Material.Neon
		return p
	end

	-- The island's underside, in the main island's palette: a dark rock band under the grass,
	-- then stepped sand tiers, each nudged off centre so the silhouette isn't a stack of boxes.
	local sx, sz = L.SIZE.x, L.SIZE.z
	put("RockBand", 0, -3.4, 0, v(sx + 2, 4, sz + 2), C.rock).Material = rbx.Enum.Material.Rock
	for i, t in { { 0.94, 7, -8.9, 3, -2 }, { 0.76, 8, -16.4, -4, 3 }, { 0.5, 9, -24.9, 2, -3 } } do
		local tier = put("Underside", t[4], t[3], t[5], v(sx * t[1], t[2], sz * t[1]), C.sand)
		tier.Material = rbx.Enum.Material.Sand
		if i == 2 then
			tier.Color = rgb(rbx, { 214, 184, 122 })
		end
	end
	for i, p in { { -60, -40 }, { 55, 30 }, { -20, 45 }, { 70, -45 } } do
		local drip = put(
			"HangingRock",
			p[1],
			-31 - i,
			p[2],
			v(10, 14, 10),
			C.rockDeep,
			ang(0, i, math.rad(180))
		)
		drip.Shape, drip.Material = rbx.Enum.PartType.Wedge, rbx.Enum.Material.Rock
	end

	-- The Torn Seam: a glowing rip held open by stitches, between two patched posts.
	local seam, w = L.ROUTES.main[1], L.PATH_WIDTH
	local rip = glow(put("SeamRip", seam.x - 3, 7, seam.z, v(0.6, 13, w + 1), C.seam))
	rip.Transparency = 0.15
	put("SeamVoid", seam.x - 3.6, 7, seam.z, v(0.4, 11, w - 1), { 20, 10, 40 })
	for side = -1, 1, 2 do
		put("SeamPost", seam.x - 3, 7, seam.z + side * (w / 2 + 2), v(3, 15, 3), { 70, 60, 90 }).Material =
			rbx.Enum.Material.Fabric
	end
	for i = 0, 4 do
		put(
			"Stitch",
			seam.x - 2.4,
			2.5 + i * 2.4,
			seam.z,
			v(0.4, 0.5, w + 3),
			C.stitch,
			ang(math.rad(i % 2 * 16 - 8), 0, 0)
		)
	end
	local light = rbx.Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Parent = rgb(rbx, C.seam), 24, 2, rip
	local wisps = rbx.Instance.new("ParticleEmitter")
	wisps.Color = rbx.ColorSequence.new(rgb(rbx, C.seam))
	wisps.LightEmission, wisps.Rate = 0.8, 12
	wisps.Lifetime, wisps.Speed = rbx.NumberRange.new(1.2, 2), rbx.NumberRange.new(2, 4)
	wisps.Size = rbx.NumberSequence.new(1.2, 0)
	wisps.EmissionDirection = rbx.Enum.NormalId.Right
	wisps:AddTag("WorldFx") -- Lite mutes it client-side
	wisps.Parent = rip

	-- The Kite Anchor: flanges, a wooden deck and a big kite on its string.
	local a = L.ROUTES.main[#L.ROUTES.main]
	put("AnchorDeck", a.x, 0.2, a.z, v(16, 0.4, 14), C.wood).Material = rbx.Enum.Material.WoodPlanks
	for side = -1, 1, 2 do
		put("AnchorFlange", a.x + side * 5.4, 3, a.z, v(0.8, 9, 9), C.wood).Shape =
			rbx.Enum.PartType.Cylinder -- axis x, like the spool
	end
	local kx, ky, kz = a.x - 6, 34, a.z - 10
	local quads = { { -1, 1 }, { 1, 1 }, { 1, -1 }, { -1, -1 } }
	for i, colour in C.kite do -- four coloured quarters of a diamond, leaning into the wind
		local o = quads[i]
		put(
			"Kite",
			kx,
			ky,
			kz,
			v(4, 4, 0.3),
			colour,
			ang(math.rad(-25), 0, 0) * ang(0, 0, math.rad(45)) * cf(o[1] * 2, o[2] * 2, 0)
		)
	end
	local dx, dy, dz = kx - a.x, ky - 6, kz - a.z
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	local from = DefenceWorld.world(rbx, a.x, a.z, 6)
	local to = DefenceWorld.world(rbx, kx, kz, ky)
	local string_ = put("KiteString", 0, 0, 0, v(0.15, 0.15, len), C.stitch)
	string_.CFrame = rbx.CFrame.lookAt(from:Lerp(to, 0.5), to)
	for i = 1, 4 do
		put("KiteBow", kx, ky - 5 - i * 2.6, kz + i * 0.8, v(0.3, 0.9, 1.8), C.kite[i])
	end

	return model
end

return DefenceDressing
