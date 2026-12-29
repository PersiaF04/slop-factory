--!strict
-- The simulator's world (#723), built from the spec at server start: a spawn plaza with the
-- Train spot, the egg pedestal and the shop stand, then one area per zone, each further out and
-- higher than the last, behind a gate that shows its unlock cost. Anchored parts only (no
-- models from the Creator Store), so it streams with StreamingEnabled. `rbx` holds the engine
-- types: the globals in game, @lune/roblox in tests.

-- In Roblox the shared modules live in ReplicatedStorage.Simulator, out of a relative path's
-- reach from ServerScriptService; Lune specs (no `game`) load the source tree's copy.
local Space = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Space)
	else require("../shared/Space")
local CritterPlates = if game
	then require(game:GetService("ReplicatedStorage").Simulator.CritterPlates)
	else require("../shared/CritterPlates")
local RaceTrack = if game
	then require(game:GetService("ReplicatedStorage").Simulator.RaceTrack)
	else require("../shared/RaceTrack")
local RaceMeshes = if game
	then require(game:GetService("ReplicatedStorage").Simulator.RaceMeshes)
	else require("../shared/RaceMeshes")
local MinigameList = if game
	then require(game:GetService("ReplicatedStorage").Simulator.MinigameList)
	else require("../shared/MinigameList")

local World = {}

World.STEP = { x = 150, y = 30 } -- each zone sits this much further out and higher
World.PAD = 80 -- zone platform width
World.PLAZA = 108 -- (#1756) 60 -> 108 across: 3.2x the area, room for a signpost per minigame
-- Plaza signposts stand on this ring, at these bearings (degrees, +x = 0, +z = 90): the south
-- arc and a north-east pair, clear of the east walkway (0), the race pad (180), the AFK ramp
-- (270), the egg and shop (+-40) and Kite Rush's hub bridge and Sand-Portal (~200-230).
World.SIGN_RING, World.SIGN_BEARINGS =
	46, { 50, 60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160, 290, 302 }
-- Trees on the arcade plaza (x, z), in the gaps between the stations, paths and signs.
World.PLAZA_TREES = { { -19, -40 }, { -8, -29 }, { 43, -20 }, { 44, 20 }, { 0, 28 }, { -18, 18 } }
World.THEME = { primary = "#4dabf7", accent = "#ffd43b" } -- for a spec without one
World.MATERIALS = { "Grass", "Slate", "Basalt", "Sand", "Glacier" } -- one look per zone, cycled
World.PROPS = { "Tree", "Rock", "Crystal" } -- each zone's scenery, cycled
-- Every prop a spec zone's `scenery` may name (#852 H3); the schema's enum is this list.
World.SCENERY_KINDS = {
	"Tree",
	"Rock",
	"Crystal",
	"JellyTree",
	"NoodleCoral",
	"MeatballBoulder",
	"Toaster",
	"YarnBall",
	"FaceStone",
}
World.SCENERY = 10 -- props per zone, seeded from the slug so every game's map is its own

function World.build(
	config: any,
	rules: any,
	MapKit: any,
	rbx: any,
	parent: any,
	eggMaker: ((name: string, at: any, root: any, into: any) -> any?)?
): any
	local palette = MapKit.palette(config.theme or World.THEME)
	local function colour(rgb: { number }): any
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	local function block(into: any, name: string, size: any, at: any, rgb: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, at
		part.Color, part.TopSurface, part.BottomSurface =
			colour(rgb), rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		part.Parent = into
		return part
	end
	local function label(on: any, text: string)
		local gui = rbx.Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset, gui.MaxDistance =
			rbx.UDim2.fromScale(10, 3), rbx.Vector3.new(0, on.Size.Y / 2 + 3, 0), 150
		local text_ = rbx.Instance.new("TextLabel")
		text_.Size, text_.BackgroundTransparency, text_.TextScaled =
			rbx.UDim2.fromScale(1, 1), 1, true
		text_.Font, text_.TextColor3, text_.TextStrokeTransparency =
			rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), 0
		text_.Text = text
		text_.Parent = gui
		gui.Parent = on
	end
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		return m
	end
	-- Painted-on text for a sign board's front face (BillboardGuis float above a part;
	-- a map-style sign has the words on the board).
	local function faceText(on: any, text: string)
		local gui = rbx.Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize = rbx.Enum.NormalId.Front, rbx.Vector2.new(700, 250)
		local t = rbx.Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.TextScaled = rbx.UDim2.fromScale(1, 1), 1, true
		t.Font, t.TextColor3, t.Text = rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), text
		t.Parent, gui.Parent = gui, on
	end
	local v, at = rbx.Vector3.new, rbx.CFrame.new

	local root = model("World", nil)
	-- The plaza stays streamed in: the HUD's first steps point at its stations.
	local plaza = model("Plaza", root)
	plaza.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local arcade = config.world and config.world.arcade
	-- A cylinder part lies on its X axis; quarter-turn it so the disc stands flat.
	local function disc(
		name: string,
		diam: number,
		h: number,
		y: number,
		rgb: { number },
		mat: any
	): any
		local p = block(
			plaza,
			name,
			v(h, diam, diam),
			at(0, y, 0) * rbx.CFrame.Angles(0, 0, math.rad(90)),
			rgb
		)
		p.Material = mat
		return p
	end
	if arcade then
		-- (#974) beside a hand-built map the plaza is a round cloud island like the hub:
		-- grass disc, a wider grass rim stepping down, a sand skirt, a rock underside.
		disc("Floor", World.PLAZA, 2, -1, { 96, 172, 84 }, rbx.Enum.Material.Grass)
		disc("GrassRim", World.PLAZA + 10, 1, -1.6, { 72, 148, 66 }, rbx.Enum.Material.Grass)
		disc("Sand", World.PLAZA + 6, 2, -3, { 226, 202, 152 }, rbx.Enum.Material.Sand)
		disc("Rock", World.PLAZA - 4, 3, -5, { 122, 106, 96 }, rbx.Enum.Material.Slate)
	else
		block(plaza, "Floor", v(World.PLAZA, 2, World.PLAZA), at(0, -1, 0), palette.light)
	end
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.5, 0)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, plaza
	local trainSpot = block(plaza, "TrainSpot", v(12, 1, 12), at(-30, 0.5, 0), palette.primary)
	trainSpot.Material = rbx.Enum.Material.Neon
	label(trainSpot, config.train.currency)
	-- A hatch station: a pedestal, the egg (an EggMeshes model at about 5 studs when
	-- `eggMaker` places one, else the ball — the pet-model fallback pattern) and its label.
	local function stand(into: any, eggCfg: { name: string, cost: number }, cf: any)
		block(into, "EggPedestal", v(6, 4, 6), cf, palette.ground)
		local shell = block(into, "Egg", v(4, 5, 4), cf * at(0, 4.5, 0), palette.accent)
		shell.Shape = rbx.Enum.PartType.Ball
		if eggMaker and eggMaker(eggCfg.name, shell.CFrame, shell, into) then
			shell.Transparency = 1
		end
		label(shell, `{eggCfg.name}: {eggCfg.cost} {config.egg.currency}`)
	end
	stand(plaza, config.egg, at(30, 2, -26))
	local shop = model("ShopStand", plaza)
	block(shop, "Counter", v(10, 3, 4), at(30, 1.5, 26), palette.ground)
	for side = -1, 1, 2 do
		block(shop, "Post", v(1, 8, 1), at(30 + side * 4.5, 4, 28), palette.ground)
	end
	label(block(shop, "Roof", v(12, 1, 6), at(30, 8.5, 27), palette.accent), config.name)

	-- Signposts (#974): beside a hand-built map, a wooden post and painted board per side
	-- game lines the plaza's back rim, pointing players at the arcade's games.
	-- (#1756) one per minigame the Config runs, round the rim, each board facing spawn.
	local function signpost(text: string, bearing: number)
		local a = math.rad(bearing)
		local foot = v(math.cos(a), 0, math.sin(a)) * World.SIGN_RING
		local face = at(foot) * rbx.CFrame.Angles(0, math.pi / 2 - a, 0) -- front to spawn
		local post = block(plaza, "SignPost", v(1, 6, 1), face * at(0, 3, 0), { 122, 84, 50 })
		post.Material = rbx.Enum.Material.Wood
		local board = block(plaza, "Board", v(7, 2.5, 0.6), face * at(0, 6.75, 0), palette.accent)
		board.Material = rbx.Enum.Material.Wood
		faceText(board, text)
	end
	if arcade then
		for i, entry in MinigameList.list(config, 0) do
			local bearing = World.SIGN_BEARINGS[i]
			if bearing then
				signpost(entry.name, bearing)
			end
		end
		-- Stone paths out from spawn: east to the zone walkway, west past the train pad to the
		-- race pad, north to the AFK ramp, and to the egg and the shop.
		for _, to in
			{
				{ World.PLAZA / 2, 0 },
				{ -World.PLAZA / 2, 0 },
				{ 0, -World.PLAZA / 2 },
				{ 30, -26 },
				{ 30, 26 },
			}
		do
			local finish = v(to[1], 0.1, to[2])
			local path = block(
				plaza,
				"Path",
				v(6, 0.2, math.sqrt(to[1] ^ 2 + to[2] ^ 2)),
				rbx.CFrame.lookAt(v(to[1] / 2, 0.1, to[2] / 2), finish),
				{ 196, 180, 150 }
			)
			path.Material, path.CanCollide = rbx.Enum.Material.Cobblestone, false
		end
	end

	-- The AFK Cloud (#888): a floating island off the plaza's back edge, climbed by a ramp,
	-- where standing still banks a slow trickle (rules.AFK). Persistent like the plaza.
	local afk = rules.AFK
	local cloud = model("AfkCloud", root)
	cloud.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local pad =
		block(cloud, "Pad", v(afk.size, 2, afk.size), at(afk.x, afk.y - 1, afk.z), palette.light)
	pad.Material = rbx.Enum.Material.Glacier
	label(pad, afk.name)
	for _, puff in
		{ -- puffs on the rim
			{ -afk.size / 2, -4 },
			{ afk.size / 2, 6 },
			{ 2, -afk.size / 2 },
			{ -afk.size / 2, afk.size / 4 },
			{ afk.size / 2, -afk.size / 4 },
			{ -afk.size / 4, -afk.size / 2 },
		}
	do
		local b = block(
			cloud,
			"Puff",
			v(8, 8, 8),
			at(afk.x + puff[1], afk.y - 1, afk.z + puff[2]),
			palette.light
		)
		b.Shape = rbx.Enum.PartType.Ball
	end
	-- The gap between the plaza's back edge and the cloud's near edge, and the pad's height.
	local run, rise = -(afk.z + afk.size / 2) - World.PLAZA / 2, afk.y
	block(
		cloud,
		"Ramp",
		v(14, 1, math.sqrt(run * run + rise * rise) + 2),
		at(afk.x, rise / 2, -(World.PLAZA / 2 + run / 2))
			* rbx.CFrame.Angles(math.atan(rise / run), 0, 0),
		palette.light
	)

	-- One builder per scenery kind (World.SCENERY_KINDS): a new prop is a new entry here.
	local function ball(into: any, name: string, size: number, cf: any, rgb: { number }): any
		local part = block(into, name, v(size, size, size), cf, rgb)
		part.Shape = rbx.Enum.PartType.Ball
		return part
	end
	local dress: { [string]: (any, any, number) -> () } = {
		Tree = function(area, base, k)
			block(area, "Trunk", v(1.5, 6, 1.5) * k, base * at(0, 3 * k, 0), palette.ground)
			ball(area, "Crown", 7 * k, base * at(0, 8 * k, 0), palette.primary)
		end,
		Rock = function(area, base, k)
			local rock =
				block(area, "Rock", v(5, 3, 4) * k, base * at(0, 1.5 * k, 0), palette.ground)
			rock.Material = rbx.Enum.Material.Slate
		end,
		Crystal = function(area, base, k)
			local tilt = base * rbx.CFrame.Angles(math.rad(15), 0, 0) * at(0, 3 * k, 0)
			block(area, "Crystal", v(2, 6, 2) * k, tilt, palette.accent).Material =
				rbx.Enum.Material.Neon
		end,
		-- A wobbly see-through jelly tree: a bendy stalk under a stack of shrinking blobs.
		JellyTree = function(area, base, k)
			local stalk = base * rbx.CFrame.Angles(0, 0, math.rad(8)) * at(0, 4 * k, 0)
			block(area, "JellyStalk", v(1.2, 8, 1.2) * k, stalk, palette.accent).Transparency = 0.3
			for n, size in { 8, 6, 4 } do
				local blob =
					ball(area, "Jelly", size * k, base * at(0, (7 + n * 3) * k, 0), palette.primary)
				blob.Material, blob.Transparency = rbx.Enum.Material.Glass, 0.35
			end
		end,
		-- Coral of noodles: thin curling strands fanning up from one root.
		NoodleCoral = function(area, base, k)
			for n = 1, 5 do
				local fan = base * rbx.CFrame.Angles(0, math.rad(n * 72), math.rad(20 + n * 4))
				block(area, "Noodle", v(0.6, 7, 0.6) * k, fan * at(0, 3.5 * k, 0), palette.accent)
			end
		end,
		-- A meatball boulder: a big rough ball with a splash of sauce on top.
		MeatballBoulder = function(area, base, k)
			local meat = ball(area, "Meatball", 6 * k, base * at(0, 3 * k, 0), palette.ground)
			meat.Material = rbx.Enum.Material.Pebble
			block(area, "Sauce", v(4, 0.6, 4) * k, base * at(0, 6 * k, 0), palette.primary)
		end,
		-- A toaster floating off the ground, a slice of toast popping out of its slot.
		Toaster = function(area, base, k)
			block(area, "Toaster", v(6, 4, 4) * k, base * at(0, 9 * k, 0), palette.light)
			local toast = base * rbx.CFrame.Angles(0, 0, math.rad(10)) * at(0, 12 * k, 0)
			block(area, "Toast", v(4, 3, 0.6) * k, toast, palette.accent)
		end,
		-- A yarn ball the size of a shed, two knitting needles stuck through it.
		YarnBall = function(area, base, k)
			local yarn = ball(area, "Yarn", 8 * k, base * at(0, 4 * k, 0), palette.primary)
			yarn.Material = rbx.Enum.Material.Fabric
			for _, lean in { -25, 25 } do
				local needle = base * rbx.CFrame.Angles(math.rad(lean), 0, 0) * at(0, 6 * k, 0)
				block(area, "Needle", v(0.4, 12, 0.4) * k, needle, palette.light)
			end
		end,
		-- A humming standing stone with a face: two glowing eyes and a wide mouth.
		FaceStone = function(area, base, k)
			block(area, "FaceStone", v(4, 9, 2) * k, base * at(0, 4.5 * k, 0), palette.ground)
			for _, side in { -1, 1 } do
				local eye = base * at(side * k, 6.5 * k, -1.1 * k)
				block(area, "Eye", v(0.8, 0.8, 0.3) * k, eye, palette.accent).Material =
					rbx.Enum.Material.Neon
			end
			block(area, "Mouth", v(2.6, 0.5, 0.3) * k, base * at(0, 4 * k, -1.1 * k), palette.light)
		end,
	}
	if arcade then -- (#1756) the bigger plaza's shade trees
		for _, spot in World.PLAZA_TREES do
			dress.Tree(plaza, at(spot[1], 0, spot[2]), 1)
		end
	end

	-- A floating space island (#977): a neon halo ring under the pad's edge, a stepped
	-- rock cone hanging below and free-floating shards, seeded so every build matches
	-- the Space.islands plan the client predicts.
	local function islandDress(area: any, x: number, y: number, z: number, seed: string)
		local function ring(diam: number, h: number, dy: number, rgb: { number }, mat: any)
			local p = block(
				area,
				"Ring",
				v(h, diam, diam),
				at(x, y + dy, z) * rbx.CFrame.Angles(0, 0, math.rad(90)),
				rgb
			)
			p.Shape, p.Material = rbx.Enum.PartType.Cylinder, mat
			return p
		end
		ring(World.PAD * 1.4, 2, -4, palette.accent, rbx.Enum.Material.Neon)
		for n, size in { 0.8, 0.5, 0.28 } do
			ring(World.PAD * size, 5, -5 - n * 8, palette.ground, rbx.Enum.Material.Slate).Name =
				`Rock{n}`
		end
		local spin = MapKit.random(MapKit.seed(`{seed}/island`))
		for n = 1, 4 do
			local angle, r = spin() * math.pi * 2, World.PAD * (0.75 + spin() * 0.5)
			local shard = block(
				area,
				`Shard{n}`,
				v(3, 4 + spin() * 6, 3),
				at(x + math.cos(angle) * r, y - 12 + spin() * 36, z + math.sin(angle) * r)
					* rbx.CFrame.Angles(spin() * 0.6, spin() * 3, 0),
				palette.primary
			)
			shard.Material = rbx.Enum.Material.Slate
		end
	end

	local zones = model("Zones", root)
	local pads: { [string]: any } = {}
	local chests: { [string]: any } = {} -- zone id -> its Sky Obby chest (#888)
	local shades = { palette.primary, palette.ground, palette.light }
	local half = World.PAD / 2
	local previous = v(World.PLAZA / 2, 0, 0) -- where the last walkway left off
	local spaceIslands = {} -- zone id -> its Space.islands row (#977)
	for _, island in Space.islands(config) do
		spaceIslands[island.zone.id] = island
	end
	for index, zone in config.zones do
		local area = model(zone.id, zones)
		area:SetAttribute("Zone", zone.id)
		local island = spaceIslands[zone.id]
		-- Space zones leave the ground grid for the island ring; the rest step out and
		-- up from the plaza as before.
		local x, y, z =
			World.PLAZA / 2 + 40 + half + (index - 1) * World.STEP.x, (index - 1) * World.STEP.y, 0
		if island then
			x, y, z = island.x, island.y, island.z
		end
		local ground = block(
			area,
			"Ground",
			v(World.PAD, 2, World.PAD),
			at(x, y - 1, z),
			shades[(index - 1) % 3 + 1]
		)
		ground.Material = rbx.Enum.Material[World.MATERIALS[(index - 1) % #World.MATERIALS + 1]]
		pads[zone.id] = ground
		if island then
			islandDress(area, x, y, z, `{config.slug or config.name}/{zone.id}`)
		end
		-- The spec's own scenery for the zone, or the template's cycle of plain props.
		-- Zones that sell their own egg get a hatch station on the pad's far corner.
		if zone.egg then
			stand(area, zone.egg, at(x + half - 7, y + 2, z + half - 7))
		end
		if not island then -- islands wear shards instead of the prop scatter
			local kinds = zone.scenery or { World.PROPS[(index - 1) % #World.PROPS + 1] }
			local seed = MapKit.seed(`{config.slug or config.name}/{zone.id}`)
			local clear = { { 0, 0 }, { -half, 0 } } -- the landing spot and the gate stay open
			for _, prop in MapKit.scatter(seed, kinds, World.SCENERY, World.PAD - 12, clear, 10) do
				local base = at(x + prop.x, y, z + prop.z)
					* rbx.CFrame.Angles(0, math.rad(prop.rotation), 0)
				dress[prop.prop](area, base, prop.scale)
			end
			-- A walkway up from the plaza or the last zone; islands are reached by the
			-- zone's Go button, not on foot.
			local edge = v(x - half, y, 0)
			local length = (edge - previous).Magnitude
			block(
				area,
				"Walkway",
				v(8, 1, length),
				rbx.CFrame.lookAt((edge + previous) / 2, edge) * at(0, -0.5, 0),
				palette.light
			)
			previous = v(x + half, y, 0)
		end
		local gate = model("Gate", area)
		for side = -1, 1, 2 do
			block(
				gate,
				"Pillar",
				v(2, 14, 2),
				at(x - half + 1, y + 7, z + side * 6),
				palette.ground
			)
		end
		local arch = block(gate, "Arch", v(2, 2, 14), at(x - half + 1, y + 15, z), palette.accent)
		label(
			arch,
			if zone.cost > 0 then `{zone.name}: {zone.cost} {config.train.currency}` else zone.name
		)
		if (config.minigames or {}).obby then
			-- Sky Obby (#888): a floating course per zone, irregular from the map's seed;
			-- the top step's chest pays on a per-player, per-zone cooldown.
			local spin = MapKit.random(MapKit.seed(`{config.slug or config.name}/{zone.id}/obby`))
			local course = model("SkyObby", area)
			local px, py, pz = x + half - 6, y + 8, z + (spin() - 0.5) * 20
			local pastels =
				{ { 255, 182, 193 }, { 176, 224, 230 }, { 255, 218, 185 }, { 221, 255, 196 } }
			for step = 1, 7 do
				px += (spin() - 0.3) * 14
				py += 5 + spin() * 7
				pz += (spin() - 0.5) * 36
				local size = 5 + spin() * 5
				if arcade then
					-- (#974) pastel cloud discs; flat tops at the old pad height — ball tops slid.
					local puff = block(
						course,
						`Step{step}`,
						v(1.5, size, size),
						at(px, py, pz) * rbx.CFrame.Angles(0, 0, math.rad(90)),
						pastels[(step - 1) % #pastels + 1]
					)
					puff.Shape = rbx.Enum.PartType.Cylinder
				else
					block(course, `Step{step}`, v(size, 1.5, size), at(px, py, pz), palette.accent)
				end
			end
			local chest =
				block(course, "ObbyChest", v(4, 3, 3), at(px, py + 2.5, pz), palette.accent)
			chest:SetAttribute("Zone", zone.id)
			label(chest, rules.OBBY.label)
			chests[zone.id] = chest
		end
	end
	root.Parent = parent
	return { root = root, pads = pads, afk = pad, chests = chests }
end

-- The side-game area's offset (spec world.arcade): the template builds at the origin and the
-- server shifts it here, beside a hand-built map; identity without one.
function World.shift(config: any, rbx: any): any
	local arcade = config.world and config.world.arcade
	return if arcade then rbx.CFrame.new(arcade.x, arcade.y, arcade.z) else rbx.CFrame.new()
end

-- The EggMeshes model an egg's name maps to ("Jiggle Egg" -> JiggleEgg), or nil: callers
-- then keep the ball. `store` is ReplicatedStorage.EggMeshes, absent outside Kite Rush.
function World.eggModel(store: any?, name: string): any?
	return store and store:FindFirstChild((name:gsub("%s+", "")))
end

-- The map's windblown tree for the Defence board (#1937 fix): the map nests it as
-- WindsweptAutumnTree_00N (Model) > "Roblox Generated Object" (Model) > body_geom
-- (MeshPart), so match the Model by name, then its first MeshPart descendant. nil
-- keeps the part fallback (a place without the map).
function World.treeMesh(root: any): any?
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and d.Name:match("^WindsweptAutumnTree") then
			local mesh = d:FindFirstChildWhichIsA("MeshPart", true)
			if mesh then
				return mesh
			end
		end
	end
	return nil
end

-- The built world's anchors for Markers.anchors (#755): the same names an art-first map tags.
function World.anchors(config: any, built: any): { [string]: any }
	local plaza, pads = built.root.Plaza, {}
	for index, zone in config.zones do
		pads[index] = built.pads[zone.id]
	end
	return {
		Spawn = plaza.Spawn,
		TrainPad = plaza.TrainSpot,
		HatchStation = plaza.EggPedestal,
		Shop = plaza.ShopStand.Counter,
		ZoneSpawn = pads,
	}
end

-- Sky and light per theme: a bright day for a light primary colour, a dusk for a dark one, with
-- the haze tinted from the theme and procedural clouds (no skybox assets to upload or borrow).
World.SKY = {
	day = { clock = 14, brightness = 3, density = 0.3, haze = 1, cover = 0.55, stars = 0 },
	dusk = { clock = 18, brightness = 2, density = 0.4, haze = 2.5, cover = 0.7, stars = 3000 },
}

function World.preset(theme: { primary: string }): string
	local hex = theme.primary
	local function channel(i: number): number
		return tonumber(string.sub(hex, 2 + i * 2, 3 + i * 2), 16) :: number / 255
	end
	local luma = 0.299 * channel(0) + 0.587 * channel(1) + 0.114 * channel(2)
	return if luma >= 0.45 then "day" else "dusk"
end

function World.sky(config: any, MapKit: any, rbx: any, lighting: any, terrain: any?)
	local theme = config.theme or World.THEME
	local preset, palette = World.SKY[World.preset(theme)], MapKit.palette(theme)
	local function tint(rgb: { number }, white: number): any
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]):Lerp(rbx.Color3.new(1, 1, 1), white)
	end
	lighting.ClockTime, lighting.Brightness = preset.clock, preset.brightness
	lighting.OutdoorAmbient = tint(palette.light, 0.6)
	local sky = rbx.Instance.new("Sky")
	sky.StarCount, sky.SunAngularSize, sky.Parent = preset.stars, 14, lighting
	local atmosphere = rbx.Instance.new("Atmosphere")
	atmosphere.Density, atmosphere.Haze = preset.density, preset.haze
	atmosphere.Color, atmosphere.Decay = tint(palette.light, 0.5), tint(palette.primary, 0.2)
	atmosphere.Parent = lighting
	if terrain then
		local clouds = rbx.Instance.new("Clouds")
		clouds.Cover, clouds.Density, clouds.Parent = preset.cover, 0.7, terrain
	end
end

-- Equipped pets fly beside their owner on a visible string, like kites. Each one chases its own
-- slot attachment on the root through AlignPosition and AlignOrientation (#1192), so it trails
-- and settles instead of sitting welded; the owner simulates it (World.own) and physics
-- replicates it, with no per-frame remotes. Rebuilt on every equip change and respawn; coloured
-- by rarity (commonest primary, rarest accent). Each pet carries its `Level` and `Slot`, and a
-- `Plate` attachment the client's nameplate hangs from; each slot keeps its `Rest` offset for
-- the client's hover bob.
World.PET_COLOURS = { "primary", "light", "accent" }
-- Align responsiveness, and the string's slack in studs past its slot.
World.FOLLOW = table.freeze({ position = 22, orientation = 14, slack = 24 })

-- Equipped items' levels (CritterPlates.level), in Inventory.equipped's order over the same save;
-- like it, skipping items whose id `known` (the collection's byId) lacks.
function World.levels(inventory: any, known: { [string]: any }): { number }
	local levels = {}
	for _, item in inventory or {} do
		if item.equipped and known[item.id] then
			table.insert(levels, CritterPlates.level(item))
		end
	end
	return levels
end

-- The owner simulates its pets, so they follow without lag on their screen.
function World.own(pets: any, player: any)
	for _, part in pets:GetDescendants() do
		if part:IsA("BasePart") then
			pcall(part.SetNetworkOwner, part, player) -- refused while a part is anchored
		end
	end
end

-- One pet's follow: its art's welds re-pinned to its own hang part, then aligned to its slot.
local function follow(rbx: any, root: any, top: any, hang: any, slot: any): any
	for _, weld in top:GetDescendants() do
		if weld:IsA("WeldConstraint") and weld.Part0 == root then
			if weld.Part1 == hang then
				weld:Destroy()
			else
				weld.Part0 = hang
			end
		end
	end
	local tail = rbx.Instance.new("Attachment")
	tail.Name, tail.Parent = "Follow", hang
	local move = rbx.Instance.new("AlignPosition")
	move.Attachment0, move.Attachment1 = tail, slot
	move.Responsiveness, move.MaxForce, move.MaxVelocity =
		World.FOLLOW.position, math.huge, math.huge
	move.Parent = hang
	local turn = rbx.Instance.new("AlignOrientation")
	turn.Attachment0, turn.Attachment1 = tail, slot
	turn.Responsiveness, turn.MaxTorque = World.FOLLOW.orientation, math.huge
	turn.MaxAngularVelocity, turn.Parent = math.huge, hang
	return tail
end

-- `models` (ArtWorld.pets) draws a pet from its generated model when the spec has one (#755).
function World.pets(
	config: any,
	MapKit: any,
	rbx: any,
	character: any,
	equipped: { any },
	models: any?,
	levels: { number }?
): any?
	local old = character:FindFirstChild("Pets")
	if old then
		old:Destroy()
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	for _, slot in if root then root:GetChildren() else {} do
		if slot:IsA("Attachment") and slot:GetAttribute("Rest") then
			slot:Destroy()
		end
	end
	if not root or #equipped == 0 then
		return nil
	end
	local palette, ranks = MapKit.palette(config.theme or World.THEME), {}
	for rank, rarity in config.collection.rarities do
		ranks[rarity.name] = math.min(rank, #World.PET_COLOURS)
	end
	local hold = root:FindFirstChild("PetString") or rbx.Instance.new("Attachment")
	hold.Name, hold.Parent = "PetString", root
	local pets = rbx.Instance.new("Model")
	pets.Name = "Pets"
	for index, pet in equipped do
		local rest = rbx.Vector3.new(CritterPlates.slot(index, #equipped))
		local slot = rbx.Instance.new("Attachment")
		slot:SetAttribute("Rest", rest) -- before it parents, so the client sees both at once
		slot.Name, slot.Position, slot.Parent = `PetSlot{index}`, rest, root
		local at = root.CFrame * rbx.CFrame.new(rest)
		local art = models and models.make(pet.id, at, root, pets)
		local part = art or rbx.Instance.new("Part")
		if not art then
			part.Name, part.Shape = pet.id, rbx.Enum.PartType.Ball
			part.Size, part.CFrame = rbx.Vector3.new(2, 2, 2), at
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			local rgb = palette[World.PET_COLOURS[ranks[pet.rarity] or 1]]
			part.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
			part.Parent = pets
		end
		local top = part
		while top.Parent and top.Parent ~= pets do
			top = top.Parent -- the pet's own child of Pets: its model, or the ball
		end
		local tail = follow(rbx, root, top, part, slot)
		top:SetAttribute("Level", levels and levels[index] or 1)
		top:SetAttribute("Slot", index)
		local plate = rbx.Instance.new("Attachment")
		plate.Name, plate.Position, plate.Parent = "Plate", rbx.Vector3.new(0, 2, 0), part
		local rope = rbx.Instance.new("RopeConstraint")
		-- Slack enough never to tug the owner; the aligns do the following. Hidden: a rope that
		-- slack hangs a loop through the floor (Persia, 12-27), so a Beam draws the string.
		rope.Attachment0, rope.Attachment1, rope.Visible = hold, tail, false
		rope.Length = rest.Magnitude + World.FOLLOW.slack
		rope.Parent = part
		local line = rbx.Instance.new("Beam")
		line.Name, line.Attachment0, line.Attachment1 = "String", hold, tail
		line.Width0, line.Width1, line.Segments, line.FaceCamera = 0.08, 0.08, 1, true
		line.Color = rbx.ColorSequence.new(rbx.Color3.fromRGB(70, 60, 80))
		line.Parent = part
	end
	pets.Parent = character
	return pets
end

-- Storm Piñata (#888): one storm cloud hangs high over the plaza, seeded off-centre so every
-- game's map hangs it somewhere different. Lives in the map tree under `Minigames`.
-- #1756 upscale: more, bigger lumps over twice the old +-8 spread (~50 studs across, 3x the old
-- ~28-stud cloud's footprint) and a piñata to match. The seed offset shrinks to +-PLAZA/5 so
-- the wider orb burst still stops short of the Meadow Hub (bbox x <= 433; the arcade's x 500).
World.CLOUD = { lumps = 12, spread = 32, size = { 1.2, 2.2 }, pinata = 10 }
World.ORB_FIELD = 104 -- studs square a burst scatters over: 3x the old 60x60 (spec orbs 10 -> 30)
function World.pinata(config: any, MapKit: any, rbx: any, parent: any): any
	local v, at, c = rbx.Vector3.new, rbx.CFrame.new, World.CLOUD
	local random = MapKit.random(MapKit.seed(`{config.slug or config.name}/pinata`))
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "Minigames", parent
	local cloud = rbx.Instance.new("Model")
	cloud.Name, cloud.Parent = "StormPinata", root
	local off = World.PLAZA * 0.4
	local cx, cy, cz = (random() - 0.5) * off, 60 + random() * 20, (random() - 0.5) * off
	for i = 1, c.lumps do
		local lump = rbx.Instance.new("Part")
		lump.Name, lump.Shape, lump.Anchored = `Lump{i}`, rbx.Enum.PartType.Ball, true
		lump.Size = v(8, 5, 8) * (c.size[1] + random() * (c.size[2] - c.size[1]))
		lump.CFrame = at(
			cx + (random() - 0.5) * c.spread,
			cy + (random() - 0.5) * 6,
			cz + (random() - 0.5) * c.spread
		)
		lump.Color, lump.Material = rbx.Color3.fromRGB(80, 80, 110), rbx.Enum.Material.SmoothPlastic
		lump.CanCollide, lump.CanQuery, lump.CanTouch = false, true, false
		lump.Parent = cloud
	end
	local drop = rbx.Instance.new("Part") -- the piñata itself, hung under the lumps
	drop.Name, drop.Shape, drop.Anchored = "Pinata", rbx.Enum.PartType.Ball, true
	drop.Size, drop.CFrame = v(c.pinata, c.pinata, c.pinata), at(cx, cy - 14, cz)
	drop.Color, drop.Material = rbx.Color3.fromRGB(250, 190, 60), rbx.Enum.Material.Neon
	drop.CanCollide, drop.CanQuery, drop.CanTouch = false, true, false
	drop.Parent = cloud
	cloud.PrimaryPart = drop
	return cloud
end

-- One burst's orbs: an irregular seeded scatter rained around the cloud, at reach height.
-- The server wires each orb's Touched and pays through the gain path; `round` reseeds.
function World.orbs(
	config: any,
	MapKit: any,
	rbx: any,
	cloud: any,
	count: number,
	round: number
): { any }
	local v = rbx.Vector3.new
	local centre = cloud.PrimaryPart.CFrame
	local seed = MapKit.seed(`{config.slug or config.name}/pinata-orbs-{round}`)
	local orbs = {}
	for i, prop in MapKit.scatter(seed, { "Orb" }, count, World.ORB_FIELD, {}, 4) do
		local orb = rbx.Instance.new("Part")
		orb.Name, orb.Shape, orb.Anchored = `BreezeOrb{i}`, rbx.Enum.PartType.Ball, true
		orb.Size = v(3, 3, 3)
		local ground = World.shift(config, rbx).Y -- the plaza floor, wherever it was shifted
		orb.CFrame = rbx.CFrame.new(centre.X + prop.x, ground + 4 + (i % 3) * 2, centre.Z + prop.z)
		orb.Color, orb.Material = rbx.Color3.fromRGB(140, 220, 255), rbx.Enum.Material.Neon
		orb.CanCollide, orb.CanQuery = false, false
		orb.Parent = cloud.Parent
		table.insert(orbs, orb)
	end
	return orbs
end

-- Gust Catch (#888, vast #1756): each window the server hangs `stars` neon stars in a
-- STAR_FIELD square of sky by the plaza. `side` is MapKit.scatter's full width: 220 (was 110,
-- 4x the area) with 120 stars (was 30) keeps one star per ~403 stud^2. `east` slides the
-- field off the Meadow Hub (bbox ends x 433): from the arcade's x 500 it spans x 435..655, so
-- no star hangs over an island. Stars sit in `tiers` x `step` layers from y `low` (60..213, was
-- 60..179). Anchored (an unanchored star free-fell out of the band in ~3 s; anchored is also
-- cheaper than 120 physics parts) and CanQuery off, no collision: a touch catches. 120 parts
-- live at once, swept at the close; the farthest is ~300 studs from the plaza, inside
-- TargetRadius 512, each star streaming on its own under the Minigames folder.
World.STAR_FIELD = { side = 220, east = 45, low = 60, tiers = 10, step = 17 }
function World.stars(
	config: any,
	MapKit: any,
	rbx: any,
	parent: any,
	count: number,
	round: number
): { any }
	local v, field = rbx.Vector3.new, World.STAR_FIELD
	local seed = MapKit.seed(`{config.slug or config.name}/gust-stars-{round}`)
	local stars = {}
	for i, prop in MapKit.scatter(seed, { "Star" }, count, field.side, {}, 5) do
		local star = rbx.Instance.new("Part")
		star.Name, star.Shape, star.Anchored = `Star{i}`, rbx.Enum.PartType.Ball, true
		star.Size = v(2.5, 2.5, 2.5)
		local y = field.low + (i % field.tiers) * field.step
		star.CFrame = World.shift(config, rbx) * rbx.CFrame.new(field.east + prop.x, y, prop.z)
		star.Color, star.Material = rbx.Color3.fromRGB(255, 214, 90), rbx.Enum.Material.Neon
		star.CanCollide, star.CanQuery = false, false
		star.Parent = parent
		table.insert(stars, star)
	end
	return stars
end

-- Kite Race (#888): a join pad floats off the plaza's west edge and the course runs `course`
-- studs of open sky from it, seeded with lane hazards and boost rings. The returned obstacle
-- and ring tables carry each set-piece's (dist, lane, alt) track position — the server owns
-- hits analytically, the parts are the dressed set (no collision).
World.RACE_KINDS = { "Cloud", "Windmill", "Goose", "Toaster", "Laundry" }
World.RACE_LANE = 10 -- studs between lanes
World.RACE_ALT = 12 -- studs between height steps
function World.race(config: any, MapKit: any, rbx: any, parent: any, store: any?): any
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local race = (config.minigames or {}).race or {}
	local lanes, course = race.lanes or 3, race.course or 1500
	local random = MapKit.random(MapKit.seed(`{config.slug or config.name}/race`))
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "Race", parent
	-- Persistent: the client waits on RacePad before it mounts the HUD, and the 1500-stud
	-- course never streamed in whole under Atomic streaming (#1604), so no HUD appeared.
	root.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local pad = rbx.Instance.new("Part")
	pad.Name, pad.Anchored, pad.Size = "RacePad", true, v(14, 1, 14)
	pad.CFrame = at(-World.PLAZA / 2 - 12, 0.5, 0)
	pad.Color, pad.Material = rbx.Color3.fromRGB(255, 214, 90), rbx.Enum.Material.Neon
	pad.Parent = root
	-- The Blender launch deck (#1756): once RaceMeshes/LaunchDeck carries a MeshId it
	-- dresses the pad (60×40 studs around it); the part keeps the tap, the queue spot
	-- and its collision, just unseen. `store` is ReplicatedStorage.RaceMeshes.
	local deck = store and RaceMeshes.ready(store:FindFirstChild("LaunchDeck"))
	if deck then
		local art = deck.Parent and deck.Parent:IsA("Model") and deck.Parent:Clone() or deck:Clone()
		art.Name = "LaunchDeck"
		local bbCf, bbSize = art:GetBoundingBox()
		art:PivotTo(RaceMeshes.seatAt(rbx, bbCf, bbSize, pad.CFrame, pad.Size.Y))
		art.Parent = root
		pad.Transparency, pad.CastShadow = 1, false
	end
	-- The course origin: one lane-spacing's breadth per lane, three height steps, +X onward.
	-- 40 out and 60 up, yawed to run away from the plaza: the +X heading crossed its
	-- east-edge obby stairs (#1902 round 3). RaceTrack.origin is the one transform.
	local origin = RaceTrack.origin(pad, rbx.CFrame)
	local function spot(dist: number, lane: number, alt: number): any
		return origin * at(dist, alt * World.RACE_ALT, (lane - (lanes + 1) / 2) * World.RACE_LANE)
	end
	local function piece(
		into: any,
		name: string,
		size: any,
		cf: any,
		r: number,
		g: number,
		b: number
	)
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
		p.Color, p.CanCollide, p.CanTouch = rbx.Color3.fromRGB(r, g, b), false, false
		p.Parent = into
		return p
	end
	-- Each hazard is a small original model dressed from primitives around its track spot.
	local function hazard(kind: string, cf: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = kind, root
		if kind == "Cloud" then
			for i = 1, 3 do
				local lump = piece(
					m,
					`Puff{i}`,
					v(7, 5, 7),
					cf * at((i - 2) * 5, (i % 2) * 2, 0),
					90,
					90,
					120
				)
				lump.Shape = rbx.Enum.PartType.Ball
			end
		elseif kind == "Windmill" then
			piece(m, "Pole", v(2, 14, 2), cf * at(0, -7, 0), 150, 120, 90)
			piece(
				m,
				"Blades",
				v(1, 12, 12),
				cf * rbx.CFrame.Angles(0, 0, math.rad(45)),
				235,
				225,
				200
			)
		elseif kind == "Goose" then
			local body = piece(m, "Body", v(5, 4, 4), cf, 245, 245, 240)
			body.Shape = rbx.Enum.PartType.Ball
			piece(m, "Beak", v(2, 1, 1), cf * at(3, 1, 0), 255, 160, 40)
		elseif kind == "Toaster" then
			piece(m, "Body", v(6, 5, 4), cf, 180, 180, 190)
			piece(m, "Slot", v(4, 0.5, 3), cf * at(0, 2.6, 0), 40, 40, 45)
		else -- Laundry: a hanging line with two shirts
			piece(m, "Line", v(1, 1, 14), cf, 220, 220, 220)
			piece(m, "Shirt1", v(0.5, 3, 3), cf * at(0, -2, -3), 120, 170, 255)
			piece(m, "Shirt2", v(0.5, 3, 3), cf * at(0, -2, 3), 255, 130, 140)
		end
		return m
	end
	local obstacles = {}
	local dist = 120
	while dist < course - 80 do
		local count = if random() < 0.3 and lanes > 1 then 2 else 1
		local used = {}
		for _ = 1, count do
			local lane = 1 + math.floor(random() * lanes)
			if not used[lane] then
				used[lane] = true
				local alt = math.floor(random() * 3)
				local kind = World.RACE_KINDS[1 + math.floor(random() * #World.RACE_KINDS)]
				table.insert(obstacles, {
					dist = dist,
					lane = lane,
					alt = alt,
					kind = kind,
					node = hazard(kind, spot(dist, lane, alt)),
				})
			end
		end
		dist += 80 + random() * 50
	end
	local rings = {}
	for dist2 = 100, course - 100, 200 do
		local lane = 1 + math.floor(random() * lanes)
		local alt = math.floor(random() * 3)
		local ring =
			piece(root, `BoostRing{dist2}`, v(1, 8, 8), spot(dist2, lane, alt), 140, 255, 170)
		ring.Material, ring.Shape = rbx.Enum.Material.Neon, rbx.Enum.PartType.Cylinder
		table.insert(rings, { dist = dist2, lane = lane, alt = alt, node = ring })
	end
	local finish = piece(
		root,
		"Finish",
		v(4, 30, lanes * World.RACE_LANE + 10),
		origin * at(course, 15, 0),
		255,
		255,
		255
	)
	-- The client predicts from the same track maths: step sizes travel on the model.
	root:SetAttribute("LaneStep", World.RACE_LANE)
	root:SetAttribute("AltStep", World.RACE_ALT)
	root:SetAttribute("Lanes", lanes)
	root:SetAttribute("Course", course)
	return {
		model = root,
		pad = pad,
		origin = origin,
		laneStep = World.RACE_LANE,
		altStep = World.RACE_ALT,
		obstacles = obstacles,
		rings = rings,
		finish = finish,
	}
end

-- The teaser island (#888, first 60 seconds): the first zone that costs Breeze floats above
-- spawn as a small seeded grass island with a giant see-through gate naming the Breeze it
-- needs, so a fresh player always sees the next buy. Decorative — travel is the Go button.
World.NEXT_ISLAND = { y = 150, z = -160 } -- above the plaza, behind its back rim
function World.nextIsland(config: any, MapKit: any, rbx: any, parent: any): any?
	local next_ = nil -- the first zone a player still has to buy
	for _, zone in config.zones or {} do
		if (zone.cost or 0) > 0 then
			next_ = zone
			break
		end
	end
	if not next_ then
		return nil
	end
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local random = MapKit.random(MapKit.seed(`{config.slug or config.name}/next-island`))
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "NextIsland", parent
	local base = World.shift(config, rbx) * at(0, World.NEXT_ISLAND.y, World.NEXT_ISLAND.z)
	local function part(name: string, size: any, cf: any, rgb: { number }, mat: any): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
		p.Color, p.Material = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), mat
		p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		p.Parent = root
		return p
	end
	local function disc(name: string, diam: number, h: number, cf: any, rgb: { number }, mat: any)
		-- A cylinder part lies on its X axis; quarter-turn it so the disc stands flat.
		local p = part(name, v(h, diam, diam), cf * rbx.CFrame.Angles(0, 0, math.rad(90)), rgb, mat)
		return p
	end
	local neon = { 140, 220, 255 }
	disc("Ground", 44, 2, base, { 96, 172, 84 }, rbx.Enum.Material.Grass)
	disc("Rim", 52, 1, base * at(0, -1.4, 0), { 72, 148, 66 }, rbx.Enum.Material.Grass)
	disc("Rock", 30, 4, base * at(0, -4, 0), { 122, 106, 96 }, rbx.Enum.Material.Slate)
	disc("Tip", 16, 6, base * at(0, -9, 0), { 122, 106, 96 }, rbx.Enum.Material.Slate) -- a stepped underside reads as floating
	-- The gate: two glassy posts and a lintel, all see-through, across the island's crown.
	for side = -1, 1, 2 do
		local post = part(
			`Post{side}`,
			v(2.5, 22, 2.5),
			base * at(side * 9, 12, 0),
			neon,
			rbx.Enum.Material.Neon
		)
		post.Transparency = 0.45
	end
	local lintel =
		part("Lintel", v(22, 2.5, 2.5), base * at(0, 22, 0), neon, rbx.Enum.Material.Neon)
	lintel.Transparency = 0.45
	local sign =
		part("GateSign", v(16, 4, 0.5), base * at(0, 26.5, 0), neon, rbx.Enum.Material.Neon)
	sign.Transparency = 1 -- the words carry it; the slab just anchors the billboard
	-- Seeded shards bobbing beside the island, so every game's teaser is its own shape.
	for i = 1, 3 do
		local shard = part(
			`Shard{i}`,
			v(4, 6, 4) * (0.7 + random() * 0.6),
			base * at((random() - 0.5) * 40, -14 - random() * 6, (random() - 0.5) * 40),
			{ 122, 106, 96 },
			rbx.Enum.Material.Slate
		)
		shard.CanCollide = false
	end
	local gui = rbx.Instance.new("BillboardGui")
	gui.Size, gui.StudsOffset, gui.MaxDistance =
		rbx.UDim2.fromScale(16, 4), rbx.Vector3.new(0, 0, 0), 250
	local text = rbx.Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency, text.TextScaled = rbx.UDim2.fromScale(1, 1), 1, true
	text.Font, text.TextColor3, text.TextStrokeTransparency =
		rbx.Enum.Font.FredokaOne, rbx.Color3.new(1, 1, 1), 0
	text.Text = `{next_.name}: {next_.cost} {config.train.currency}`
	text.Parent, gui.Parent = gui, sign
	root:SetAttribute("Zone", next_.id)
	return root
end

-- Fuse machine + Enchant altar (#888): a plaza prop per spec block, each carrying a
-- ProximityPrompt named for the client panels — "FuseMachine" opens the fuse grid,
-- "EnchantAltar" the altar; the panels trigger the prompt by name, no remote wires it.
-- `text` is Rules.MACHINE_TEXT; absent blocks build nothing.
function World.machines(config: any, rbx: any, parent: any, text: any): any?
	local fuse, enchant = (config :: any).fuse, (config :: any).enchant
	if not fuse and not enchant then
		return nil
	end
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local base = World.shift(config, rbx)
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "Machines", parent
	local function block(name: string, size: any, cf: any, rgb: { number }, mat: any): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
		p.Color, p.Material = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), mat
		p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		p.Parent = root
		return p
	end
	local function prompt(on: any, name: string, object: string, action: string)
		local p = rbx.Instance.new("ProximityPrompt")
		p.Name, p.ObjectText, p.ActionText = name, object, action
		p.RequiresLineOfSight, p.MaxActivationDistance = false, 14
		p.KeyboardKeyCode, p.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
		-- Off until the client panel ships; the panel's mount flips Enabled on its prompt.
		p.Enabled = false
		p.Parent = on
	end
	-- The machine sits by the egg stand; the altar by the shop. Both face the plaza's heart.
	if fuse then
		local m = at(-18, 0, -12)
		block(
			"Base",
			v(7, 3, 7),
			base * m * at(0, 1.5, 0),
			{ 96, 106, 128 },
			rbx.Enum.Material.Metal
		)
		local drum = block(
			"Drum",
			v(5, 4, 5),
			base * m * at(0, 5, 0) * rbx.CFrame.Angles(0, 0, math.rad(90)),
			{ 140, 220, 255 },
			rbx.Enum.Material.Neon
		)
		drum.Shape = rbx.Enum.PartType.Cylinder
		block(
			"Hopper",
			v(3, 4, 3),
			base * m * at(0, 7.5, -2),
			{ 72, 82, 104 },
			rbx.Enum.Material.Metal
		)
		prompt(drum, "FuseMachine", text.fuse, text.fuseGo)
	end
	if enchant then
		local m = at(-18, 0, 12)
		block(
			"Dais",
			v(8, 1, 8),
			base * m * at(0, 0.5, 0),
			{ 122, 106, 96 },
			rbx.Enum.Material.Slate
		)
		block(
			"Pillar",
			v(2, 5, 2),
			base * m * at(0, 3.5, 0),
			{ 88, 96, 116 },
			rbx.Enum.Material.Marble
		)
		local shard = block(
			"Shard",
			v(3, 5, 3),
			base * m * at(0, 8, 0) * rbx.CFrame.Angles(0, math.rad(45), 0),
			{ 170, 140, 255 },
			rbx.Enum.Material.Neon
		)
		shard.Shape = rbx.Enum.PartType.Ball
		prompt(shard, "EnchantAltar", text.enchant, text.enchantGo)
	end
	return root
end

return World
