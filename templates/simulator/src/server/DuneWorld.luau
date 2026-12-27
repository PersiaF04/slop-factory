--!strict
-- The Endless Dune-Cloud (#1017): the event place's world, all code-built. A golden desert
-- island floats in a starry orange sky with two glowing moons and scattered cinnamon dust
-- storms; sand dunes hump and curved wind-swept ridges run across it; four layered rock mesas
-- float above it, each reached by riding a swirling Spice-Wind thermal; the Desert Chosen
-- stands by the spawn. All of it sits in named folders under the DuneCloud model (Ground,
-- Dunes, Mesas, Thermals, Horizon, Camp). The layout tables are the contract the thermal,
-- chest and Wurm lanes read. Deps are injected so specs run it.
local DuneWorld = {}

DuneWorld.SIZE = 260 -- the island's sand slab, studs square, its top at y = 0
-- Mesa tops (x, y, z): each holds a hidden chest.
DuneWorld.MESAS = { { 90, 70, 0 }, { -80, 85, 50 }, { -40, 60, -95 }, { 50, 95, -80 } }
-- Thermals (x, z, top): one beside each mesa, rising past its top, and two out on the dunes.
DuneWorld.THERMALS = {
	{ 66, 0, 90 },
	{ -58, 38, 105 },
	{ -28, -70, 80 },
	{ 36, -58, 115 },
	{ 20, 70, 60 },
	{ -95, -20, 60 },
}
DuneWorld.THERMAL_RADIUS = 14
DuneWorld.NPC = { 14, 0, 14 } -- the Desert Chosen, beside the spawn
-- Wind-swept dune ridges (centre x, z, arc radius, start angle, crest height): each a curved
-- crest of RIDGE_SEGMENTS sharp-backed segments, a long windward slope and a steep lee face.
DuneWorld.RIDGES = {
	{ 40, 70, 45, 3.6, 10 },
	{ -75, -60, 40, 0.3, 8 },
	{ 100, -40, 35, 1.8, 12 },
	{ -45, 85, 30, 5.0, 7 },
	{ 10, -80, 35, 1.9, 9 },
}
DuneWorld.RIDGE_SEGMENTS = 4
-- Landmarks out on the sand (x, z): a wrecked kite, a wrecked caravan, the oasis.
DuneWorld.LANDMARKS = { kite = { -100, 80 }, caravan = { 85, 75 }, oasis = { -100, -100 } }
DuneWorld.TRAIL = 4 -- sand plumes over the Mega-Wurm's path while the sand rumbles

local GOLD, ROCK, SPICE = { 232, 186, 96 }, { 176, 112, 72 }, { 255, 140, 40 }
local DUST, MOON, MASK, EYES = { 160, 82, 45 }, { 236, 240, 255 }, { 60, 52, 48 }, { 80, 190, 255 }
local BAND, SLATE = { 210, 146, 92 }, { 120, 78, 56 } -- a mesa's lighter strata, its dark root
local WOOD, CLOTH, LEAF, WATER = { 120, 80, 50 }, { 220, 60, 50 }, { 90, 150, 60 }, { 60, 150, 190 }

function DuneWorld.build(rbx: any, into: any, lighting: any): any
	local v, at, mat = rbx.Vector3.new, rbx.CFrame.new, rbx.Enum.Material
	local island = rbx.Instance.new("Model")
	island.Name = "DuneCloud"
	island.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent -- clients read the thermals
	-- Every part lands in the group being built (a named Folder or Model), never loose.
	local here = island
	local function group(name: string, class: string?, parent: any?): any
		local g = rbx.Instance.new(class or "Folder")
		g.Name, g.Parent = name, parent or island
		here = g
		return g
	end
	local function part(name: string, size: any, where: any, rgb: { number }, material: any): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, where
		p.Color, p.Material = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), material
		p.Parent = here
		return p
	end
	local function disc(name: string, h: number, d: number, x: number, y: number, z: number, rgb, m)
		local p = part(name, v(h, d, d), at(x, y, z) * rbx.CFrame.Angles(0, 0, math.pi / 2), rgb, m)
		p.Shape = rbx.Enum.PartType.Cylinder
		return p
	end
	local function ball(name: string, d: number, where: any, rgb: { number }, material: any): any
		local p = part(name, v(d, d, d), where, rgb, material)
		p.Shape = rbx.Enum.PartType.Ball
		return p
	end
	group("Ground")
	part("Sand", v(DuneWorld.SIZE, 8, DuneWorld.SIZE), at(0, -4, 0), GOLD, mat.Sand)
	ball("Belly", 200, at(0, -104, 0), ROCK, mat.Sandstone) -- its top stays 4 studs under the sand
	for i = 1, 10 do -- dune humps, half sunk into the slab
		local a, r = i * 2.4, 30 + (i * 37) % 80
		ball("Dune", 26 + (i * 13) % 24, at(math.cos(a) * r, -10, math.sin(a) * r), GOLD, mat.Sand)
	end
	group("Dunes")
	for _, ridge in DuneWorld.RIDGES do
		local step = 23 / ridge[3]
		for j = 0, DuneWorld.RIDGE_SEGMENTS - 1 do
			local a, h = ridge[4] + j * step, ridge[5] * (0.7 + 0.3 * math.sin(j * 1.3 + ridge[4]))
			local crest = at(
				ridge[1] + math.cos(a) * ridge[3],
				h / 2 - 1,
				ridge[2] + math.sin(a) * ridge[3]
			) * rbx.CFrame.Angles(0, -(a + math.pi / 2), 0)
			for side, depth in { h * 1.8, h * 0.6 } do -- windward, then the steep lee face
				local face = part(
					"Ridge",
					v(26, h, depth),
					crest * rbx.CFrame.Angles(0, side * math.pi, 0) * at(0, 0, -depth / 2),
					GOLD,
					mat.Sand
				)
				face.Shape = rbx.Enum.PartType.Wedge
			end
		end
	end
	local chests = {}
	local mesas = group("Mesas")
	for _, m in DuneWorld.MESAS do
		-- A layered mesa: a broad top with a rock outcrop, two narrower strata ledges stepping
		-- in under it (clear of its thermal) and a dark root.
		local x, y, z = m[1], m[2], m[3]
		group("Mesa", "Model", mesas)
		disc("MesaTop", 12, 32, x, y - 6, z, ROCK, mat.Sandstone)
		disc("Outcrop", 5, 10, x - 7, y + 2.5, z - 6, BAND, mat.Sandstone)
		disc("Ledge", 10, 22, x + 1, y - 17, z - 1, BAND, mat.Sandstone)
		disc("Ledge", 10, 14, x - 1, y - 27, z + 1, ROCK, mat.Sandstone)
		ball("MesaRoot", 14, at(x, y - 33, z), SLATE, mat.Slate)
		ball("Boulder", 4, at(x - 12, y + 1, z + 7), BAND, mat.Rock)
		-- A chest model: the box (its prompt), a lid hinged on its back edge, a spice burst.
		local box = group("MesaChest", "Model", here)
		local chest = part("Chest", v(4, 3, 3), at(m[1] + 6, m[2] + 1.5, m[3] + 4), ROCK, mat.Wood)
		local lid =
			part("ChestLid", v(4.2, 1, 3.2), at(m[1] + 6, m[2] + 3.4, m[3] + 4), SPICE, mat.Metal)
		chest.Parent, lid.Parent = box, box
		local burst = rbx.Instance.new("ParticleEmitter")
		burst.Name, burst.Enabled, burst.Rate = "Burst", false, 0
		burst.Color = rbx.ColorSequence.new(rbx.Color3.fromRGB(SPICE[1], SPICE[2], SPICE[3]))
		burst.Speed, burst.SpreadAngle = rbx.NumberRange.new(12, 24), rbx.Vector2.new(40, 40)
		burst.Lifetime, burst.LightEmission = rbx.NumberRange.new(0.6, 1.2), 0.6
		burst.Size = rbx.NumberSequence.new(0.8, 0)
		burst.Parent = chest
		local hinge = at(0, -0.5, 1.6)
		local open = lid.CFrame * hinge * rbx.CFrame.Angles(1.9, 0, 0) * hinge:Inverse()
		table.insert(
			chests,
			{ box = chest, lid = lid, shut = lid.CFrame, open = open, burst = burst }
		)
	end
	-- Spice-Wind thermals: an invisible trigger column (the kite client and the server read its
	-- size and `Top`) carrying a rising spice-dust emitter and three ribbons twisting up it.
	local thermals = group("Thermals")
	local spice, dust =
		rbx.Color3.fromRGB(SPICE[1], SPICE[2], SPICE[3]), rbx.Color3.fromRGB(255, 214, 150)
	for _, th in DuneWorld.THERMALS do
		local r = DuneWorld.THERMAL_RADIUS
		local column = part(
			"Thermal",
			v(th[3], r * 2, r * 2),
			at(th[1], th[3] / 2, th[2]),
			SPICE,
			mat.SmoothPlastic
		)
		column.CFrame = column.CFrame * rbx.CFrame.Angles(0, 0, math.pi / 2) -- local X is up
		column.Shape, column.Transparency, column.Parent = rbx.Enum.PartType.Cylinder, 1, thermals
		column.CanCollide, column.CanQuery, column.CanTouch, column.CastShadow =
			false, false, false, false
		column:SetAttribute("Top", th[3])
		local swirl = rbx.Instance.new("ParticleEmitter")
		swirl.Name, swirl.Rate, swirl.EmissionDirection = "SpiceDust", 24, rbx.Enum.NormalId.Right
		swirl.Color = rbx.ColorSequence.new(spice, dust)
		swirl.Size = rbx.NumberSequence.new({
			rbx.NumberSequenceKeypoint.new(0, 1),
			rbx.NumberSequenceKeypoint.new(1, 4),
		})
		swirl.Transparency = rbx.NumberSequence.new({
			rbx.NumberSequenceKeypoint.new(0, 1),
			rbx.NumberSequenceKeypoint.new(0.2, 0.45),
			rbx.NumberSequenceKeypoint.new(1, 1),
		})
		swirl.Lifetime, swirl.Speed = rbx.NumberRange.new(3, 5), rbx.NumberRange.new(4, 10)
		swirl.Acceleration, swirl.Drag = v(0, 6, 0), 0.4
		swirl.RotSpeed, swirl.SpreadAngle = rbx.NumberRange.new(-120, 120), rbx.Vector2.new(25, 25)
		swirl.LightEmission, swirl.Parent = 0.5, column
		-- Ribbons: three helixes, each a full turn in two Beams (a half turn apiece). Every
		-- attachment's axis is the column's tangent there, so each Bezier bows round it.
		for k = 0, 2 do
			local last
			for j = 0, 2 do
				local a = k * 2 * math.pi / 3 + j * math.pi
				local point = rbx.Instance.new("Attachment")
				point.CFrame = rbx.CFrame.fromMatrix(
					v((j - 1) * th[3] / 2, math.cos(a) * r, math.sin(a) * r),
					v(0, -math.sin(a), math.cos(a)),
					v(1, 0, 0)
				)
				point.Parent = column
				if last then
					local ribbon = rbx.Instance.new("Beam")
					ribbon.Name, ribbon.Attachment0, ribbon.Attachment1 = "Ribbon", last, point
					ribbon.CurveSize0, ribbon.CurveSize1, ribbon.Segments = r * 1.33, r * 1.33, 20
					ribbon.Width0, ribbon.Width1, ribbon.FaceCamera = 2 + j, 3 + j, true
					ribbon.Color, ribbon.LightEmission = rbx.ColorSequence.new(spice, dust), 0.8
					ribbon.Transparency = rbx.NumberSequence.new(
						if j == 1 then 0.9 else 0.5,
						if j == 1 then 0.5 else 1
					)
					ribbon.Parent = column
				end
				last = point
			end
		end
	end
	-- Landmarks: a reason to cross the sand, each a named Model.
	local landmarks, A = group("Landmarks"), rbx.CFrame.Angles
	local k = DuneWorld.LANDMARKS.kite -- a crashed kite: a tilted sail, crossed spars, its tail
	group("WreckedKite", "Model", landmarks)
	local sail = at(k[1], 3, k[2]) * A(0.5, 0.6, 0)
	part("Sail", v(0.6, 16, 16), sail * A(math.pi / 4, 0, 0), CLOTH, mat.Fabric)
	for _, spar in { A(0, 0, math.pi / 2), A(0, math.pi / 2, 0) } do
		part("Spar", v(23, 0.8, 0.8), sail * spar, WOOD, mat.Wood).Shape =
			rbx.Enum.PartType.Cylinder
	end
	for j = 1, 4 do
		part(
			"Bow",
			v(1.2, 0.4, 2.4),
			at(k[1] + 6 + j * 4, 0.2, k[2] + 4 + math.sin(j) * 3) * A(0, j, 0),
			SPICE,
			mat.Fabric
		)
	end
	local c = DuneWorld.LANDMARKS.caravan -- a caravan half sunk: wagon, canopy, wheels, crates
	group("Caravan", "Model", landmarks)
	local wagon = at(c[1], 2, c[2]) * A(0, 0.4, 0.2)
	part("Wagon", v(10, 5, 6), wagon, WOOD, mat.WoodPlanks)
	part("Canopy", v(10, 6, 6), wagon * at(0, 2.5, 0), GOLD, mat.Fabric).Shape =
		rbx.Enum.PartType.Cylinder
	for side = -1, 1, 2 do
		local wheel = part(
			"Wheel",
			v(0.8, 4, 4),
			wagon * at(side * 3, -0.5, 3.2) * A(0, math.pi / 2, 0),
			WOOD,
			mat.Wood
		)
		wheel.Shape = rbx.Enum.PartType.Cylinder
	end
	disc("Wheel", 0.8, 4, c[1] - 8, 0.4, c[2] - 3, WOOD, mat.Wood)
	part(
		"Crate",
		v(2.5, 2.5, 2.5),
		at(c[1] + 7, 1.2, c[2] - 4) * A(0, 0.7, 0),
		WOOD,
		mat.WoodPlanks
	)
	part("Crate", v(2, 2, 2), at(c[1] + 6, 1, c[2] + 5) * A(0.3, 0.2, 0), WOOD, mat.WoodPlanks)
	local o = DuneWorld.LANDMARKS.oasis -- the oasis: a pool in a grass ring under three palms
	group("Oasis", "Model", landmarks)
	disc("Grass", 0.4, 30, o[1], 0.2, o[2], LEAF, mat.Grass)
	local pool = disc("Pool", 0.4, 20, o[1], 0.45, o[2], WATER, mat.Glass)
	pool.Transparency, pool.Reflectance = 0.2, 0.25
	for j = 1, 3 do
		local a = j * 2.1
		local trunk = at(o[1] + math.cos(a) * 12, 7, o[2] + math.sin(a) * 12)
			* A(0.2 * math.sin(a), 0, -0.2 * math.cos(a))
		part("Trunk", v(1.4, 14, 1.4), trunk, WOOD, mat.Wood)
		for f = 0, 1 do
			part(
				"Frond",
				v(11, 0.4, 2.2),
				trunk * at(0, 7, 0) * A(0, f * math.pi / 2 + a, 0.15),
				LEAF,
				mat.Grass
			)
		end
	end
	ball("Rock", 5, at(o[1] + 14, 0.5, o[2] - 4), BAND, mat.Rock)
	-- The Mega-Wurm's trail: hidden plume points the dune server walks along its path.
	local trail = {}
	group("WurmTrail")
	for _ = 1, DuneWorld.TRAIL do
		local burrow = part("Burrow", v(1, 1, 1), at(0, -50, 0), GOLD, mat.Sand)
		burrow.Transparency, burrow.CanCollide, burrow.CanQuery, burrow.CanTouch =
			1, false, false, false
		local plume = rbx.Instance.new("ParticleEmitter")
		plume.Name, plume.Enabled, plume.Rate = "SandPlume", false, 40
		plume.Color = rbx.ColorSequence.new(rbx.Color3.fromRGB(GOLD[1], GOLD[2], GOLD[3]))
		plume.Size = rbx.NumberSequence.new(2, 7)
		plume.Transparency = rbx.NumberSequence.new(0.2, 1)
		plume.Lifetime, plume.Speed = rbx.NumberRange.new(1, 2), rbx.NumberRange.new(10, 18)
		plume.SpreadAngle, plume.Acceleration = rbx.Vector2.new(35, 35), v(0, -14, 0)
		plume.Parent = burrow
		table.insert(trail, { part = burrow, plume = plume })
	end
	group("Horizon")
	ball("Moon", 120, at(400, 500, -700), MOON, mat.Neon)
	ball("Moon", 70, at(-600, 350, -500), SPICE, mat.Neon)
	for i = 1, 8 do -- the cinnamon dust storms, scattered round the island at odd heights
		local a, r = i * 2.4, 210 + (i * 53) % 60
		local storm = ball(
			"DustStorm",
			90,
			at(math.cos(a) * r, (i * 17) % 40 - 10, math.sin(a) * r),
			DUST,
			mat.Sand
		)
		storm.CanCollide, storm.CanQuery, storm.Transparency = false, false, 0.55
	end
	-- The Desert Chosen: a robed figure in a futuristic desert mask with glowing blue eyes.
	local camp = group("Camp")
	group("DesertChosen", "Model", camp)
	local n = DuneWorld.NPC
	local npc = part("Robe", v(3, 6, 3), at(n[1], 3, n[3]), DUST, mat.Fabric)
	part("Mask", v(2.4, 2.4, 2.4), at(n[1], 7.2, n[3]), MASK, mat.Metal)
	for side = -1, 1, 2 do
		ball("Eye", 0.6, at(n[1] + side * 0.5, 7.4, n[3] - 1.2), EYES, mat.Neon)
	end
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame =
		"Spawn", true, v(10, 1, 10), at(0, 0.5, 0)
	spawn.Neutral, spawn.Parent = true, camp
	island.Parent = into

	lighting.ClockTime, lighting.Brightness = 19.2, 2 -- a dusky sky the stars show through
	lighting.OutdoorAmbient = rbx.Color3.fromRGB(200, 140, 90)
	local sky = rbx.Instance.new("Sky")
	sky.StarCount, sky.Parent = 3000, lighting
	-- Heat haze: a thick amber atmosphere with sun glare, and a warm tint over everything.
	local air = rbx.Instance.new("Atmosphere")
	air.Density, air.Haze, air.Glare, air.Offset = 0.38, 2.6, 0.8, 0.1
	air.Color, air.Decay = rbx.Color3.fromRGB(255, 186, 120), rbx.Color3.fromRGB(190, 92, 44)
	air.Parent = lighting
	local warm = rbx.Instance.new("ColorCorrectionEffect")
	warm.Name, warm.TintColor = "HeatTint", rbx.Color3.fromRGB(255, 236, 214)
	warm.Saturation, warm.Contrast, warm.Parent = 0.12, 0.06, lighting
	return { island = island, npc = npc, spawn = spawn, chests = chests, trail = trail }
end

return DuneWorld
