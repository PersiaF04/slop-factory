--!strict
-- The Endless Dune-Cloud (#1017): the event place's world, all code-built. A Terrain desert
-- about 2,000 studs across runs into an amber haze under a starry orange sky with two glowing
-- moons; regions (the mesa range round the spawn, the dune sea, the oasis, a canyon, the
-- harvester wreck, the Wurm's breach pit) are linked by swirling Spice-Wind thermal routes;
-- four layered rock mesas float over the spawn, each reached by a thermal; the Desert Chosen
-- stands by the spawn. Parts sit in named folders under the DuneCloud model (Dunes,
-- Mesas, Thermals, Landmarks, Horizon, Camp). The layout tables are the contract the
-- thermal, chest and Wurm lanes read. Deps are injected so specs run it.
local CloudMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CloudMeshes)
	else require("../shared/CloudMeshes")
local WurmPath = if game
	then require(game:GetService("ReplicatedStorage").Simulator.WurmPath)
	else require("../shared/WurmPath")
local RaceMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.RaceMeshes)
	else require("../shared/RaceMeshes")

local DuneWorld = {}

DuneWorld.SIZE = 2000 -- the playable desert, studs square, its sand at y = 0
DuneWorld.HORIZON = 1600 -- the Terrain sand runs this far out (past the haze), never an edge
-- Regions (x, z), each with its landmark, linked to the spawn's mesa range by thermal routes.
DuneWorld.REGIONS = {
	mesas = { 0, 0 },
	duneSea = { -650, 350 },
	oasis = { -500, -550 },
	canyon = { 550, -500 },
	harvester = { 700, 350 },
	breachPit = { 0, 750 },
}
-- Mesa tops (x, y, z): each holds a hidden chest.
DuneWorld.MESAS = { { 90, 70, 0 }, { -80, 85, 50 }, { -40, 60, -95 }, { 50, 95, -80 } }
-- Thermals (x, z, top): one beside each mesa, rising past its top, and two out on the dunes;
-- then glide routes out of the mesa range, a hop at most DuneWorld.HOP x its top apart, to
-- every region, and two cross links between regions.
DuneWorld.THERMALS = {
	{ 66, 0, 90 },
	{ -58, 38, 105 },
	{ -28, -70, 80 },
	{ 36, -58, 115 },
	{ 20, 70, 60 },
	{ -95, -20, 60 },
	{ 60, 350, 140 }, -- to the breach pit
	{ -20, 620, 150 },
	{ -330, 200, 140 }, -- to the dune sea
	{ -600, 380, 130 },
	{ -280, -250, 140 }, -- to the oasis
	{ -470, -500, 120 },
	{ 300, -280, 150 }, -- to the canyon
	{ 530, -490, 140 },
	{ 330, 160, 140 }, -- to the harvester wreck
	{ 650, 300, 140 },
	{ 700, -80, 150 }, -- canyon <-> harvester
	{ -700, -80, 150 }, -- dune sea <-> oasis
}
-- A hop's reach per stud of its top (+ Rules.THERMAL.over): the slowest kite glides about
-- 4.3 studs out per stud down (36 studs/s at 8.4 sink); this keeps a quarter in hand.
DuneWorld.HOP = 3.2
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
-- Each stands in its region: the kite in the dune sea, the caravan on the canyon floor.
DuneWorld.LANDMARKS = {
	kite = { -650, 350 },
	caravan = { 575, -525 },
	oasis = { -500, -550 },
	harvester = { 720, 380 },
}
-- The canyon: a sandstone plateau with this winding channel (x, z) cut through to the sand.
DuneWorld.CANYON = { { 320, -320 }, { 430, -410 }, { 530, -490 }, { 620, -560 }, { 780, -640 } }
DuneWorld.CANYON_WIDTH = 44
DuneWorld.TRAIL = 4 -- sand plumes over the Mega-Wurm's path while the sand rumbles
-- The breach pit: a bowl carved by an Air ball of `radius` centred `up` studs over the sand at
-- REGIONS.breachPit (WurmPath.CENTRE), its rim ringed with rock. The bowl and the ground's
-- height in it are WurmPath's, so the Wurm and the sand share one bowl.
DuneWorld.PIT = WurmPath.PIT
DuneWorld.floor = WurmPath.floor

local GOLD, ROCK, SPICE = { 232, 186, 96 }, { 176, 112, 72 }, { 255, 140, 40 }
local DUST, MOON, MASK, EYES = { 160, 82, 45 }, { 236, 240, 255 }, { 60, 52, 48 }, { 80, 190, 255 }
local BAND, SLATE = { 210, 146, 92 }, { 120, 78, 56 } -- a mesa's lighter strata, its dark root
local WOOD, CLOTH, LEAF = { 120, 80, 50 }, { 220, 60, 50 }, { 90, 150, 60 }

-- The Terrain sand's height at x/z, or 0 where Lune and the boot harness have no physics.
function DuneWorld.sandHeight(rbx: any, into: any, terrain: any?, x: number, z: number): number
	if not terrain then
		return 0
	end
	local params = nil
	if rbx.RaycastParams then
		params = rbx.RaycastParams.new()
		params.FilterType = rbx.Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
	end
	local ok, hit = pcall(function()
		return into:Raycast(rbx.Vector3.new(x, 120, z), rbx.Vector3.new(0, -240, 0), params)
	end)
	return if ok and hit then hit.Position.Y else 0
end

-- `terrain` is workspace.Terrain (nil skips the Terrain, as under Lune, which has no Fill*).
function DuneWorld.build(
	rbx: any,
	into: any,
	lighting: any,
	terrain: any?,
	chosen: any?,
	meshApi: any?
): any
	local v, at, mat = rbx.Vector3.new, rbx.CFrame.new, rbx.Enum.Material
	local island = rbx.Instance.new("Model")
	island.Name = "DuneCloud" -- streams by distance; only its Thermals model is Persistent
	local function fill(kind: string, ...: any)
		if terrain then
			terrain[kind](terrain, ...)
		end
	end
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
	-- The ground is Terrain: a sand sheet out to the horizon, humps round the spawn, and big
	-- distant dunes scattered in the haze so no edge ever shows.
	local half = DuneWorld.HORIZON -- in four quarter sheets, each a modest Terrain write
	for _, q in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		fill("FillBlock", at(q[1] * half / 2, -12, q[2] * half / 2), v(half, 24, half), mat.Sand)
	end
	for i = 1, 10 do -- dune humps, half sunk into the sand
		local a, r = i * 2.4, 30 + (i * 37) % 80
		fill("FillBall", v(math.cos(a) * r, -10, math.sin(a) * r), 13 + (i * 13) % 24 / 2, mat.Sand)
	end
	for i = 1, 24 do
		local a, r = i * 2.4, 1150 + (i * 97) % 350
		fill("FillBall", v(math.cos(a) * r, -60, math.sin(a) * r), 120 + (i * 41) % 100, mat.Sand)
	end
	local R = DuneWorld.REGIONS
	for i = 1, 12 do -- the dune sea: big rolling dunes round an open hollow (the wrecked kite)
		local a, r = i * 2.4, 130 + (i * 71) % 200
		local x, z = R.duneSea[1] + math.cos(a) * r, R.duneSea[2] + math.sin(a) * r
		fill("FillBall", v(x, -30, z), 45 + (i * 29) % 40, mat.Sand)
	end
	for i = 1, 5 do -- the mesa range's skyline: stepped buttes between the routes out
		local a, r = math.rad(({ 60, 120, 190, 270, 350 })[i]), 300 + (i * 23) % 60
		local x, z, h, w = math.cos(a) * r, math.sin(a) * r, 90 + (i * 37) % 70, 40 + (i * 11) % 30
		fill("FillCylinder", at(x, 5, z), 10, w * 1.3, mat.Sand) -- its sand apron
		fill("FillCylinder", at(x, h / 2, z), h, w, mat.Sandstone)
		fill("FillCylinder", at(x + 6, h + 12, z - 4), 24, w * 0.7, mat.Sandstone)
		fill("FillCylinder", at(x + 6, h + 25, z - 4), 2, w * 0.75, mat.Rock) -- a ledge
	end
	local cx, cz = R.canyon[1], R.canyon[2] -- the canyon: a two-tier plateau, then the channel
	fill("FillBlock", at(cx, 30, cz), v(440, 60, 340), mat.Sandstone)
	fill("FillBlock", at(cx + 20, 70, cz - 10), v(300, 20, 220), mat.Rock)
	for i = 1, #DuneWorld.CANYON - 1 do
		local p, q = DuneWorld.CANYON[i], DuneWorld.CANYON[i + 1]
		local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		local cut = at((p[1] + q[1]) / 2, 42, (p[2] + q[2]) / 2) -- its length along the cut
			* rbx.CFrame.Angles(0, math.atan2(q[1] - p[1], q[2] - p[2]), 0)
		fill("FillBlock", cut, v(DuneWorld.CANYON_WIDTH, 84, len + DuneWorld.CANYON_WIDTH), mat.Air)
	end
	local o = R.oasis -- the oasis: a spring-fed pool of real water in a grass ring
	fill("FillCylinder", at(o[1], -1.5, o[2]), 4, 42, mat.Grass)
	fill("FillCylinder", at(o[1], -3, o[2]), 6, 28, mat.Water)
	local p, pit = R.breachPit, DuneWorld.PIT -- the breach pit: deep sand, then the bowl
	fill("FillCylinder", at(p[1], -100, p[2]), 200, pit.radius + 60, mat.Sand)
	fill("FillBall", v(p[1], pit.up, p[2]), pit.radius, mat.Air)
	for i = 0, 9 do -- the rim's broken rock, leaving a gap where the rim thermal stands
		local a, r = i * math.pi / 5, pit.radius - 5 + (i * 7) % 12
		if i ~= 7 then
			fill(
				"FillBall",
				v(p[1] + math.cos(a) * r, 0, p[2] + math.sin(a) * r),
				16 + (i * 5) % 12,
				mat.Rock
			)
		end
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
	local thermals = group("Thermals", "Model")
	thermals.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent -- clients read them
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
		swirl:AddTag("WorldFx") -- Lite and reduced motion reach it through client/WorldFx (#1569)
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
	-- The oasis's three palms lean over its Terrain pool (LANDMARKS.oasis is the region's).
	group("Oasis", "Model", landmarks)
	for j = 1, 3 do
		local a = j * 2.1
		local trunk = at(o[1] + math.cos(a) * 33, 7, o[2] + math.sin(a) * 33)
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
	ball("Rock", 5, at(o[1] + 36, 0.5, o[2] - 6), BAND, mat.Rock)
	-- The harvester wreck: a spice crawler keeled over in the sand, its boom snapped up at the
	-- sky, its intake still glowing.
	local hv = DuneWorld.LANDMARKS.harvester
	group("Harvester", "Model", landmarks)
	local hull = at(hv[1], 6, hv[2]) * A(0, 0.7, 0.18)
	part("Hull", v(50, 18, 26), hull, SLATE, mat.CorrodedMetal)
	part("Cab", v(12, 10, 14), hull * at(-22, 12, 0), ROCK, mat.Metal)
	for side = -1, 1, 2 do
		part("Tread", v(54, 7, 6), hull * at(0, -9, side * 15), DUST, mat.DiamondPlate)
	end
	local boom = part("Boom", v(60, 4, 4), hull * at(30, 14, 0) * A(0, 0, 0.6), SLATE, mat.Metal)
	boom.Shape = rbx.Enum.PartType.Cylinder
	part("Stack", v(3, 14, 3), hull * at(10, 15, -7), SLATE, mat.CorrodedMetal)
	ball("Intake", 9, hull * at(-27, -2, 0), SPICE, mat.Neon)
	-- The breach pit's floor glows where the Wurm comes up: a spice vent in a crust of rock.
	group("BreachPit", "Model", landmarks)
	local bottom = DuneWorld.floor(p[1], p[2])
	ball("SpiceVent", 18, at(p[1], bottom, p[2]), SPICE, mat.Neon).CanCollide = false
	for i = 1, 3 do
		local a = i * 2.1
		local crust = at(p[1] + math.cos(a) * 16, bottom + 2, p[2] + math.sin(a) * 16)
			* A(0.3, a, 0.2)
		part("Crust", v(12, 4, 8), crust, SLATE, mat.Basalt)
	end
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
	-- The moons and dust storms mark the horizon from anywhere in the desert: keep the group
	-- streamed in for good (#1569 decision).
	local horizon = group("Horizon", "Model")
	horizon.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	ball("Moon", 300, at(1400, 1300, -2600), MOON, mat.Neon)
	ball("Moon", 180, at(-2000, 900, -1600), SPICE, mat.Neon)
	for i = 1, 8 do -- the cinnamon dust storms, scattered out past the desert's edge
		local a, r = i * 2.4, 1050 + (i * 53) % 250
		local storm = ball(
			"DustStorm",
			300,
			at(math.cos(a) * r, (i * 17) % 40 - 10, math.sin(a) * r),
			DUST,
			mat.Sand
		)
		storm.CanCollide, storm.CanQuery, storm.Transparency = false, false, 0.55
		CloudMeshes.swap(storm, "storm", 390, true) -- the storm heap in the dust's own colour
	end
	-- The Desert Chosen: the Blender rig when the game ships it, else the robed block figure.
	local camp = group("Camp")
	group("DesertChosen", "Model", camp)
	local n = DuneWorld.NPC
	local ground = DuneWorld.sandHeight(rbx, into, terrain, n[1], n[3])
	local npc = part("ChosenRoot", v(2.4, 6.7, 1.8), at(n[1], 3.35, n[3]), DUST, mat.Fabric)
	npc.Transparency, npc.CanCollide = 1, true -- the one solid root the prompt and marker ride
	local rig = nil
	if chosen then
		local ok, clone = pcall(function()
			return chosen:Clone()
		end)
		rig = if ok then clone else nil
	end
	if rig then
		rig.Name = "BlenderChosen"
		if meshApi then -- Rojo leaves MeshSize zero; the engine rebuild scales every mesh (#1164)
			for _, piece in rig:GetDescendants() do
				if piece:IsA("MeshPart") then
					RaceMeshes.rebuild(piece, meshApi.assets, meshApi.content)
				end
			end
		end
		local yaw = math.atan2(n[1], n[3]) -- the eyes' -Z front looks back at the spawn
		local home, sole = {}, math.huge
		for _, piece in rig:GetDescendants() do
			if piece:IsA("BasePart") then
				home[piece] = piece.CFrame
				sole = math.min(sole, piece.CFrame.Position.Y - piece.Size.Y / 2)
			end
		end
		if sole == math.huge then
			sole = 0
		end
		local lift = ground - sole -- the bounding-box bottom sits on the sand
		local facing = at(n[1], lift, n[3]) * rbx.CFrame.Angles(0, yaw, 0)
		for piece, cf in home do
			piece.Anchored, piece.CanCollide = true, false
			piece.CFrame = facing * cf
		end
		npc.CFrame = at(n[1], 3.35 + lift, n[3]) -- the prompt root rides the same lift
		rig.Parent = here -- placed before it enters the named tree
		local eyes = rig:FindFirstChild("Eyes", true)
		local head = rig:FindFirstChild("Head", true)
		if eyes then -- its uploaded mesh faces away; two code-built glows read instead
			eyes.Transparency, eyes.CanQuery = 1, false
		end
		if head then
			for side = -1, 1, 2 do
				local glow = ball(
					"EyeGlow",
					0.2,
					head.CFrame * at(side * 0.28, 0.04, -1.28),
					{ 255, 196, 64 },
					mat.Neon
				)
				glow.Size, glow.CanCollide = v(0.42, 0.26, 0.12), false -- a flattened amber bead, proud of the face hollow
				glow.Parent = rig
				glow:AddTag("Pulse") -- the game's Ambience animator pulses it client-side (#1168)
				glow:SetAttribute("low", 0.05)
				glow:SetAttribute("high", 0.35)
				glow:SetAttribute("speed", 1.3)
			end
		end
	else
		part("Robe", v(3, 6, 3), at(n[1], 3, n[3]), DUST, mat.Fabric)
		part("Mask", v(2.4, 2.4, 2.4), at(n[1], 7.2, n[3]), MASK, mat.Metal)
		for side = -1, 1, 2 do
			ball("Eye", 0.6, at(n[1] + side * 0.5, 7.4, n[3] - 1.2), EYES, mat.Neon)
		end
	end
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame =
		"Spawn", true, v(10, 1, 10), at(0, 0.5, 0)
	spawn.Neutral, spawn.Parent = true, camp
	island.Parent = into

	-- Golden hour, not dusk: 19.2 with a thick haze read murky green-grey (#1164 capture).
	lighting.ClockTime, lighting.Brightness = 17.5, 2.6
	lighting.OutdoorAmbient = rbx.Color3.fromRGB(200, 140, 90)
	local sky = rbx.Instance.new("Sky")
	sky.StarCount, sky.Parent = 3000, lighting
	-- Heat haze: an amber atmosphere hugging the horizon with sun glare, and a warm tint.
	local air = rbx.Instance.new("Atmosphere")
	air.Density, air.Haze, air.Glare, air.Offset = 0.34, 1.6, 0.9, 0
	air.Color, air.Decay = rbx.Color3.fromRGB(255, 176, 104), rbx.Color3.fromRGB(214, 110, 58)
	air.Parent = lighting
	local warm = rbx.Instance.new("ColorCorrectionEffect")
	warm.Name, warm.TintColor = "HeatTint", rbx.Color3.fromRGB(255, 236, 214)
	warm.Saturation, warm.Contrast, warm.Parent = 0.18, 0.08, lighting
	warm:AddTag("WorldFx") -- Lite lifts the tint client-side; the dusk air stays
	return { island = island, npc = npc, spawn = spawn, chests = chests, trail = trail }
end

return DuneWorld
