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
-- also measured as the server builds it, against PLACES below.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local Rules = require("../templates/simulator/src/shared/Rules")
local World = require("../templates/simulator/src/server/World")
local DuneWorld = require("../templates/simulator/src/server/DuneWorld")
local Afk = require("../templates/simulator/src/server/Afk")

-- Node classes that pin a texture or mesh in memory (pixels live behind asset ids, so
-- the node count is the honest proxy lune can measure).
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

local BUDGETS: { [string]: { instances: number, parts: number, textures: number } } = {
	["kite-rush"] = { instances = 40000, parts = 40000, textures = 300 },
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

-- Each kite-rush place: whether its server keeps the hub map, the world it builds at
-- runtime, and its budget (hub: the map's plus room for the runtime plaza and minigames).
local PLACES = {
	hub = {
		map = true,
		budget = { instances = 40000, parts = 40000, textures = 300 },
		build = function(config: any)
			local world = World.build(config, Rules, MapKit, roblox, nil)
			local games = roblox.Instance.new("Model")
			games.Name, games.Parent = "Minigames", world.root
			World.race(config, MapKit, roblox, games)
			World.pinata(config, MapKit, roblox, world.root)
			return world.root
		end,
	},
	afk = {
		map = false, -- Afk.start drops the hub map: the island is the whole place
		budget = { instances = 200, parts = 100, textures = 20 },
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
			return workspace
		end,
	},
	dune = {
		map = false, -- the dune server destroys every *Map model first
		budget = { instances = 2000, parts = 1500, textures = 200 }, -- 108 Beams + 26 emitters today
		build = function()
			local game = roblox.Instance.new("DataModel")
			DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"))
			return game:GetService("Workspace")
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
			local budget = BUDGETS[map.slug]
			t.expect(budget ~= nil, `no budget row for {map.slug}`)
			local b = budget :: any
			print(
				`budget: {map.slug}/{name} instances {c.instances}/{b.instances},`
					.. ` parts {c.parts}/{b.parts}, textures {c.textures}/{b.textures}`
			)
			t.expect(c.instances <= b.instances, `instances {c.instances} over {b.instances}`)
			t.expect(c.parts <= b.parts, `parts {c.parts} over {b.parts}`)
			t.expect(c.textures <= b.textures, `textures {c.textures} over {b.textures}`)
		end)
	end

	t.test("kite-rush hub, AFK and dune places each fit their budget", function()
		local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
		local map = roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
		local mapCount = count(map)
		for _, name in { "hub", "afk", "dune" } do
			local place = PLACES[name]
			local c = count(place.build(config))
			if place.map then
				c.instances += mapCount.instances
				c.parts += mapCount.parts
				c.textures += mapCount.textures
			end
			local b = place.budget
			print(
				`budget: kite-rush/{name} place instances {c.instances}/{b.instances},`
					.. ` parts {c.parts}/{b.parts}, textures {c.textures}/{b.textures}`
			)
			t.expect(
				c.instances <= b.instances,
				`{name}: instances {c.instances} over {b.instances}`
			)
			t.expect(c.parts <= b.parts, `{name}: parts {c.parts} over {b.parts}`)
			t.expect(c.textures <= b.textures, `{name}: textures {c.textures} over {b.textures}`)
			t.expect(c.parts > (if place.map then mapCount.parts else 0), `{name} builds a world`)
		end
	end)

	t.test("the budget scan really counts what it claims", function()
		local c = count(roblox.Instance.new("Part"))
		t.expect(c.instances == 1 and c.parts == 1 and c.textures == 0)
		t.expect(TEXTURE_NODES.Texture and not TEXTURE_NODES.Folder, "texture classes")
	end)
end
