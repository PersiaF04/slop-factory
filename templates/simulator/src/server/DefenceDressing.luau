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
-- The Meadow board (#1893) is 3.3x the old plateau's area with 2.7x its route length, so
-- the chevron and tree spacings grew to keep about the old part count under the budget.
DefenceDressing.CHEVRON_STEP = 24 -- studs between route chevrons (was 14 on 180 x 140)
DefenceDressing.TREE_STEP = 30 -- grid spacing of tree candidates (was 15 on 180 x 140)
DefenceDressing.TREE_CLEAR = 11 -- a tree stands this far from any route centreline
DefenceDressing.COLOURS = {
	rock = { 98, 94, 88 },
	rockDeep = { 72, 70, 68 },
	sand = { 232, 204, 140 },
	seam = { 120, 80, 235 },
	stitch = { 255, 245, 230 },
	gold = { 255, 205, 60 },
	wood = { 150, 100, 60 },
	main = { 255, 230, 120 },
	branch = { 255, 120, 90 },
	ring = { 210, 205, 195 },
	canopy = { { 110, 205, 90 }, { 255, 170, 205 }, { 255, 225, 110 }, { 140, 215, 120 } },
	kite = { { 255, 90, 90 }, { 255, 205, 60 }, { 90, 170, 255 }, { 120, 220, 140 } },
}

local function rgb(rbx: any, c: { number }): any
	return rbx.Color3.fromRGB(c[1], c[2], c[3])
end

-- Every route's centreline gap at (x, z): the smaller of main and branch.
local function clear(x: number, z: number): number
	return math.min(L.gap("main", x, z), L.gap("branch", x, z))
end

-- Builds the dressing under `parent`, beside the Persistent arena so it can stream out,
-- and hides the arena's placeholder Seam slab that the rip replaces. `tree` is a MeshPart
-- to clone for every tree (the map's real tree); without one, the trees fall back to a
-- trunk under two balls, which read as eggs on sticks in play (Persia, 12-29).
function DefenceDressing.dress(rbx: any, parent: any, arena: any?, tree: any?): any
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

	-- Chevrons down every route segment, pointing the way the drones walk.
	for _, route in { { name = "main", colour = C.main }, { name = "branch", colour = C.branch } } do
		local name, colour = route.name, route.colour
		local length = L.length(name)
		for d = 8, length - 6, DefenceDressing.CHEVRON_STEP do
			local x, z, hx, hz = L.at(name, d)
			if name == "main" or L.gap("main", x, z) > 1 then
				local heading = math.atan2(-hz, hx)
				for side = -1, 1, 2 do
					local arm = glow(
						put("Chevron", x, -DefenceWorld.SINK + 0.05, z, v(2.6, 0.1, 0.5), colour)
					)
					arm.CFrame = arm.CFrame
						* ang(0, heading + side * math.rad(35), 0)
						* cf(-1, 0, 0)
					arm.Transparency = if name == "branch" then 0.4 else 0.1
				end
			end
		end
	end

	-- A stone ring with a soft glow under every build pad.
	for _, p in L.PADS do
		put("PadRing", p.x, 0.1, p.z, v(L.PAD_SIZE + 2, 0.2, L.PAD_SIZE + 2), C.ring).Material =
			rbx.Enum.Material.Cobblestone
		glow(put("PadGlow", p.x, 0.22, p.z, v(L.PAD_SIZE + 0.8, 0.05, L.PAD_SIZE + 0.8), C.main)).Transparency =
			0.55
	end

	-- Lanterns at the main route's bends, outside the channel.
	local route = L.ROUTES.main
	for i = 2, #route - 1 do
		local p = route[i]
		local lx, lz = p.x + w * 0.9, p.z - w * 0.9
		if clear(lx, lz) < w * 0.7 then
			lx, lz = p.x - w * 0.9, p.z + w * 0.9
		end
		put("LanternPost", lx, 3, lz, v(0.6, 6, 0.6), C.wood)
		local lamp = glow(put("Lantern", lx, 6.6, lz, v(1.4, 1.4, 1.4), C.gold))
		local lit = rbx.Instance.new("PointLight")
		lit.Color, lit.Range, lit.Brightness, lit.Parent = rgb(rbx, C.gold), 14, 1.2, lamp
	end

	-- A flag on the hill.
	local h = L.HILL
	put("FlagPole", h.x, 12, h.z, v(0.5, 9, 0.5), C.stitch)
	put("Flag", h.x + 2, 15.2, h.z, v(4, 2.4, 0.2), C.branch)

	-- Pastel trees on the free grass: a grid, kept off routes, pads, the hill and the edge.
	local state = 1611 -- a tiny LCG: the same trees on every server, and in Lune
	local function roll(lo: number, hi: number): number
		state = (state * 1103515245 + 12345) % 2147483648
		return lo + (hi - lo) * state / 2147483648
	end
	local step = DefenceDressing.TREE_STEP
	for x = -sx / 2 + 8, sx / 2 - 8, step do
		for z = -sz / 2 + 8, sz / 2 - 8, step do
			local tx, tz = x + roll(-4, 4), z + roll(-4, 4)
			local nearPad = false
			for _, p in L.PADS do
				nearPad = nearPad or math.abs(p.x - tx) < 9 and math.abs(p.z - tz) < 9
			end
			local nearHill = math.sqrt((tx - h.x) ^ 2 + (tz - h.z) ^ 2) < h.radius + 6
			local nearJoin = math.abs(tx - DefenceWorld.JOIN.x) < 10
				and math.abs(tz - DefenceWorld.JOIN.z) < 10
			if
				clear(tx, tz) > DefenceDressing.TREE_CLEAR
				and not nearPad
				and not nearHill
				and not nearJoin
			then
				if tree then
					local high = roll(12, 17) -- studs tall: a board tree, not the map's 70 stud one
					local t = tree:Clone()
					t.Name, t.Anchored = "Tree", true
					t.CanCollide, t.CanQuery, t.CanTouch = false, false, false
					t.Size = tree.Size * (high / tree.Size.Y)
					t.CFrame = cf(DefenceWorld.world(rbx, tx, tz, high / 2 - 0.3))
						* ang(0, roll(0, 2 * math.pi), 0)
					t.Parent = model
					continue
				end
				local tall = roll(5, 8)
				put("Trunk", tx, tall / 2, tz, v(1.2, tall, 1.2), C.wood)
				local leaf = C.canopy[math.floor(roll(1, #C.canopy + 1 - 1e-9))]
				for k, size in { 6.5, 4.8 } do
					local ball = put(
						"Canopy",
						tx + (k - 1) * 0.8,
						tall + (k - 1) * 2.6,
						tz,
						v(size, size, size),
						leaf
					)
					ball.Shape = rbx.Enum.PartType.Ball
				end
			end
		end
	end
	return model
end

return DefenceDressing
