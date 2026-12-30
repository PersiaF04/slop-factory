-- Place budgets (#1569, beta epic #1562): each game's `map/<Name>.rbxm` is the shipped
-- world its places run (hub, AFK and event places all publish the one build), so the
-- world is what a low-end phone must hold. This deserializes every map and counts
-- instances, BaseParts and texture-bearing nodes against the table below. Going over
-- a budget fails the suite — raise one only with a reason on the issue.
--
-- KiteRushMap today: ~33k instances, ~32k parts, ~225 texture nodes, on a 2,000-stud
-- quilt — headroom for event dressing, not another map's worth.
--
-- Per place (#1569): kite-rush's hub, AFK and dune places each add a code-built world at
-- runtime (World, Afk, DuneWorld) and the AFK and dune servers drop the map, so each place is
-- also measured as the server builds it, against PLACES below. The hub is measured at its peak:
-- the map dressed as init.server does it (SkyDepth, IslandDress with its Landmarks, GateWorld)
-- and the Patchwork Sky event built over it. The event sets the map's old routes aside
-- (Parent = nil) but keeps them for its undo, so they still count.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/simulator/src/shared/Rules")
local World = require("../templates/simulator/src/server/World")
local DuneWorld = require("../templates/simulator/src/server/DuneWorld")
local Afk = require("../templates/simulator/src/server/Afk")
local SkyDepth = require("../templates/simulator/src/server/SkyDepth")
local IslandDress = require("../templates/simulator/src/server/IslandDress")
local GateWorld = require("../templates/simulator/src/server/GateWorld")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

-- Node classes that pin a texture or mesh in memory (pixels live behind asset ids, so
-- the node count is the honest proxy lune can measure). `texAssets` below is the
-- closer texture-memory measure: memory scales with UNIQUE uploads, not nodes — the
-- dune place's 108 Beams and 26 emitters all share one engine texture, so its 134
-- texture nodes pin a single upload. True bytes stay unmeasurable under lune (asset
-- ids can't be resolved offline), so the budget is in unique texture references:
-- map 1, hub 2, AFK 0, dune 1 today — the shipped places all pin the engine's
-- sparkles_main.dds (the hub adds one dressed texture). Budgets leave 5x-25x
-- headroom for dressed assets; the AFK place gets a floor of 3 for its first art.
local TEXTURE_NODES = {
	Decal = true,
	Texture = true,
	SpecialMesh = true,
	MeshPart = true,
	SurfaceAppearance = true,
	ParticleEmitter = true,
	Trail = true,
	Beam = true,
	ImageLabel = true,
	ImageButton = true,
	ViewportFrame = true,
	Highlight = true,
}

-- Properties that pin a texture upload, by class. Empty Content strings (the map's
-- Texture nodes are imported UV shells with no image) pin nothing and are skipped.
local TEXTURE_PROPS: { [string]: { string } } = {
	Decal = { "Texture" },
	Texture = { "Texture" },
	SpecialMesh = { "TextureId" },
	MeshPart = { "TextureID" },
	SurfaceAppearance = { "ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap" },
	ParticleEmitter = { "Texture" },
	Trail = { "Texture" },
	Beam = { "Texture" },
	ImageLabel = { "Image" },
	ImageButton = { "Image" },
	Sky = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" },
}

local BUDGETS: { [string]: { instances: number, parts: number, textures: number, texAssets: number } } =
	{
		["kite-rush"] = { instances = 40000, parts = 40000, textures = 300, texAssets = 25 },
	}

type Count = { instances: number, parts: number, textures: number }

local function count(map: any, into: Count?): Count
	local c = into or { instances = 0, parts = 0, textures = 0 }
	local function walk(node: any)
		c.instances += 1
		if node:IsA("BasePart") then
			c.parts += 1
		end
		if TEXTURE_NODES[node.ClassName] then
			c.textures += 1
		end
		for _, child in node:GetChildren() do
			walk(child)
		end
	end
	walk(map)
	return c
end

-- Unique texture references across the given roots: the uploads a device actually
-- holds. Two nodes sharing one asset id pin it once.
local function textureAssets(roots: { any }): number
	local assets = {}
	local function walk(node: any)
		for _, prop in TEXTURE_PROPS[node.ClassName] or {} do
			local value = node[prop]
			if type(value) == "string" and #value > 0 then
				assets[value] = true
			end
		end
		for _, child in node:GetChildren() do
			walk(child)
		end
	end
	for _, root in roots do
		walk(root)
	end
	local n = 0
	for _ in assets do
		n += 1
	end
	return n
end

-- Each kite-rush place: whether its server keeps the hub map, the world it builds at
-- runtime, and its budget (hub: the map's plus room for the runtime plaza and minigames).
-- `build` returns the counted nodes plus the roots the texture scan walks.
local PLACES = {
	hub = {
		map = true,
		budget = { instances = 40000, parts = 40000, textures = 300, texAssets = 25 },
		build = function(config: any, map: any, t: any)
			local world = World.build(config, Rules, MapKit, roblox, nil)
			local games = roblox.Instance.new("Model")
			games.Name, games.Parent = "Minigames", world.root
			World.race(config, MapKit, roblox, games)
			World.pinata(config, MapKit, roblox, world.root)
			-- The server's order: dress the map, then the event's sky. The server pivots the
			-- plaza by World.shift (Lune has no PivotTo), so its floor lands at shift * floor.
			local extras = roblox.Instance.new("Folder")
			world.root.Parent = extras
			for _, group in { map.Zones, map.Sky.HorizonIslands } do
				for _, model in group:GetChildren() do
					model.WorldPivot = model.WorldPivotData -- Lune reads the saved pivot by this name
				end
			end
			SkyDepth.dress(map, roblox, MapKit, config.slug, extras)
			local floor = (World.shift(config, roblox) * world.root.Plaza.Floor.CFrame).Position
			local plaza = { { x = floor.X, z = floor.Z } }
			local dress = IslandDress.dress(map.Zones, roblox, MapKit, config.slug, plaza)
			local gates = GateWorld.start(map, config, roblox, plaza)
			t.expect(
				dress > 0 and gates > 0,
				`the islands are dressed ({dress}) and gated ({gates})`
			)
			local tags = {
				GetTagged = function(_, tag: string)
					local found = {}
					for _, item in map:GetDescendants() do
						if item:HasTag(tag) then
							table.insert(found, item)
						end
					end
					return found
				end,
			}
			local nodes, models, aside =
				Patchwork.find(tags, roblox, nil, floor + roblox.Vector3.yAxis)
			local plan = Patchwork.plan(config, Rules, 0, config.publish.devPlaceId, nodes)
			local lighting = roblox.Instance.new("Lighting")
			lighting.ClockTime, lighting.Brightness = 14, 3 -- Lune's Lighting has no defaults
			t.expect(extras:FindFirstChild("SkyDepth") ~= nil, "the sky depth is built")
			local dressed = count(map, count(extras))
			Patchwork.apply(plan, models, roblox, lighting, extras, aside)
			t.expect(extras:FindFirstChild("PatchworkSky") ~= nil, "the event's sky is built")
			return { count = count(extras.PatchworkSky, dressed), roots = { map, extras } }
		end,
	},
	afk = {
		map = false, -- Afk.start drops the hub map: the island is the whole place
		budget = { instances = 200, parts = 100, textures = 20, texAssets = 3 },
		build = function(config: any)
			local workspace = roblox.Instance.new("DataModel"):GetService("Workspace")
			-- Only the island build runs: every other dep is a no-op sink.
			local sink
			sink = setmetatable({}, {
				__index = function()
					return sink
				end,
				__call = function()
					return sink
				end,
			})
			local players = { PlayerAdded = sink, PlayerRemoving = sink }
			function players.GetPlayers()
				return {}
			end
			Afk.start(setmetatable({
				config = config,
				rules = Rules,
				mapKit = MapKit,
				rbx = roblox,
				workspace = workspace,
				players = players,
				sky = function() end,
			}, {
				__index = function()
					return sink
				end,
			}) :: any)
			return { count = count(workspace), roots = { workspace } }
		end,
	},
	dune = {
		map = false, -- the dune server destroys every *Map model first
		budget = { instances = 2000, parts = 1500, textures = 200, texAssets = 5 }, -- 108 Beams + 26 emitters on 1 shared texture today
		build = function()
			local game = roblox.Instance.new("DataModel")
			DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"))
			local workspace = game:GetService("Workspace")
			return { count = count(workspace), roots = { workspace } }
		end,
	},
}

return function(t)
	local games = {}
	for _, slug in fs.readDir("games") do
		local dir = `games/{slug}/map`
		if fs.isDir(dir) then
			for _, file in fs.readDir(dir) do
				if string.match(file, "%.rbxm$") then
					table.insert(games, { slug = slug, file = file, path = `{dir}/{file}` })
				end
			end
		end
	end
	t.expect(#games > 0, "at least one game ships a map")

	for _, map in games do
		local name = string.match(map.file, "^(.+)%.rbxm$")
		t.test(`{map.slug}/{name} fits its place budget`, function()
			local model = roblox.deserializeModel(fs.readFile(map.path))[1]
			t.expect(model ~= nil, `deserialize {map.path}`)
			local c = count(model)
			local tex = textureAssets({ model })
			local budget = BUDGETS[map.slug]
			t.expect(budget ~= nil, `no budget row for {map.slug}`)
			local b = budget :: any
			print(
				`budget: {map.slug}/{name} instances {c.instances}/{b.instances},`
					.. ` parts {c.parts}/{b.parts}, textures {c.textures}/{b.textures},`
					.. ` texAssets {tex}/{b.texAssets}`
			)
			t.expect(c.instances <= b.instances, `instances {c.instances} over {b.instances}`)
			t.expect(c.parts <= b.parts, `parts {c.parts} over {b.parts}`)
			t.expect(c.textures <= b.textures, `textures {c.textures} over {b.textures}`)
			t.expect(tex <= b.texAssets, `texture assets {tex} over {b.texAssets}`)
		end)
	end

	t.test("kite-rush hub, AFK and dune places each fit their budget", function()
		local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		local mapCount = count(map)
		for _, name in { "hub", "afk", "dune" } do
			local place = PLACES[name]
			local built = place.build(config, map, t)
			local c = built.count
			local tex = textureAssets(built.roots)
			local b = place.budget
			print(
				`budget: kite-rush/{name} place instances {c.instances}/{b.instances},`
					.. ` parts {c.parts}/{b.parts}, textures {c.textures}/{b.textures},`
					.. ` texAssets {tex}/{b.texAssets}`
			)
			t.expect(
				c.instances <= b.instances,
				`{name}: instances {c.instances} over {b.instances}`
			)
			t.expect(c.parts <= b.parts, `{name}: parts {c.parts} over {b.parts}`)
			t.expect(c.textures <= b.textures, `{name}: textures {c.textures} over {b.textures}`)
			t.expect(tex <= b.texAssets, `{name}: texture assets {tex} over {b.texAssets}`)
			t.expect(c.parts > (if place.map then mapCount.parts else 0), `{name} builds a world`)
		end
	end)

	t.test("the budget scan really counts what it claims", function()
		local c = count(roblox.Instance.new("Part"))
		t.expect(c.instances == 1 and c.parts == 1 and c.textures == 0)
		t.expect(TEXTURE_NODES.Texture and not TEXTURE_NODES.Folder, "texture classes")
		-- Texture memory dedupes: nodes sharing one asset id pin a single upload, and
		-- empty Content strings pin none.
		local holder = roblox.Instance.new("Part")
		local a, b, blank =
			roblox.Instance.new("Decal"), roblox.Instance.new("Decal"), roblox.Instance.new("Decal")
		a.Texture, b.Texture, blank.Texture = "rbxassetid://1", "rbxassetid://1", ""
		a.Parent, b.Parent, blank.Parent = holder, holder, holder
		t.expect(textureAssets({ holder }) == 1, "shared and empty texture ids count once")
		local emitter = roblox.Instance.new("ParticleEmitter")
		emitter.Texture = "rbxassetid://2"
		emitter.Parent = holder
		t.expect(textureAssets({ holder }) == 2, "each unique texture id pins an upload")
	end)
end
