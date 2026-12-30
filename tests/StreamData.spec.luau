-- Streaming profile (#1569): StreamingTargetRadius and per-Model ModelStreamingMode can't
-- be chosen blind, so this measures each kite-rush place as built — the map, the hub at its
-- dressed peak, the AFK island, the dune desert (the same builds PlaceBudget counts). The
-- STREAM/STREAMCFG lines carry the report into CI logs; the assertions pin the facts the
-- radius and mode decisions stand on.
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

local RADII = { 64, 128, 256, 512, 1024, 2048 } -- the rings a radius choice has to cover
local FAR = 512 -- the radius spec.yaml ships today: the line between "near" and "far"

-- The hub, built as the PlaceBudget build: runtime world, dressed map, event sky.
local function hub(config: any, map: any): { any }
	local world = World.build(config, Rules, MapKit, roblox, nil)
	local games = roblox.Instance.new("Model")
	games.Name, games.Parent = "Minigames", world.root
	World.race(config, MapKit, roblox, games)
	World.pinata(config, MapKit, roblox, world.root)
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
	IslandDress.dress(map.Zones, roblox, MapKit, config.slug, plaza)
	GateWorld.start(map, config, roblox, plaza)
	local nodes, models, aside = Patchwork.find({
		GetTagged = function(_, tag: string)
			local found = {}
			for _, item in map:GetDescendants() do
				if item:HasTag(tag) then
					table.insert(found, item)
				end
			end
			return found
		end,
	}, roblox, nil, floor + roblox.Vector3.yAxis)
	local plan = Patchwork.plan(config, Rules, 0, config.publish.devPlaceId, nodes)
	local lighting = roblox.Instance.new("Lighting")
	lighting.ClockTime, lighting.Brightness = 14, 3 -- Lune's Lighting has no defaults
	Patchwork.apply(plan, models, roblox, lighting, extras, aside)
	return { map, extras }
end

local function afk(config: any): { any }
	local ws = roblox.Instance.new("DataModel"):GetService("Workspace")
	local function nop() end -- every dep but the island build is a no-op (as PlaceBudget)
	local deps -- missing fields sink to deps itself: indexable AND callable
	deps = setmetatable({
		config = config,
		rules = Rules,
		mapKit = MapKit,
		rbx = roblox,
		workspace = ws,
		sky = nop,
		GetPlayers = function()
			return {}
		end,
	}, {
		__index = function()
			return deps
		end,
		__call = nop,
	})
	deps.players = deps
	Afk.start(deps :: any)
	return { ws }
end

local function dune(): { any }
	local game = roblox.Instance.new("DataModel")
	DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"))
	return { game:GetService("Workspace") }
end

-- The spatial profile: every BasePart's distance to its NEAREST spawn pad (the map's
-- "Spawn"-tagged pads where they exist, else any SpawnLocation), the ring histogram, far
-- parts grouped by their outermost Model (few units holding most = islands; many = scatter).
local function profile(name: string, roots: { any })
	local parts, tagged, spawns, modes = {}, {}, {}, {}
	for _, root in roots do
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") then
				local unit, up = nil, d.Parent
				while up and up ~= root do
					unit = if up:IsA("Model") then up.Name else unit
					up = up.Parent
				end
				table.insert(parts, { p = d.CFrame.Position, unit = unit })
				if d:HasTag("Spawn") then
					table.insert(tagged, d.CFrame.Position)
				elseif d:IsA("SpawnLocation") then
					table.insert(spawns, d.CFrame.Position)
				end
			elseif d:IsA("Model") then
				local mode = tostring(d.ModelStreamingMode)
				modes[mode] = (modes[mode] or 0) + 1
			end
		end
	end
	local pads = if #tagged > 0 then tagged else spawns
	local ring, units = table.create(#RADII, 0), {}
	local maxR, inModel, farUnits, biggest = 0, 0, 0, 0
	for _, part in parts do
		local d = math.huge
		for _, pad in pads do
			d = math.min(d, (part.p - pad).Magnitude)
		end
		maxR = math.max(maxR, d)
		for i, radius in RADII do
			if d <= radius then
				ring[i] += 1
			end
		end
		inModel += if part.unit then 1 else 0
		if d > FAR then
			local unit = part.unit or "(loose)"
			farUnits += if units[unit] then 0 else 1
			units[unit] = (units[unit] or 0) + 1
			biggest = math.max(biggest, units[unit])
		end
	end
	local far = #parts - ring[4]
	local band, ms = "", {}
	for i, radius in RADII do
		band ..= ` r{radius}={math.floor(100 * ring[i] / #parts + 0.5)}%`
	end
	for mode, n in modes do
		table.insert(ms, `{string.match(mode, "ModelStreamingMode%.(%w+)")}={n}`)
	end
	table.sort(ms)
	print(
		`STREAM {name} parts={#parts} pads={#pads} maxR={maxR // 1}{band} far={far}`
			.. ` farUnits={farUnits} topUnit={math.floor(100 * biggest / math.max(far, 1))}%`
			.. ` inModels={math.floor(100 * inModel / #parts + 0.5)}%`
			.. ` modes=[{table.concat(ms, ",")}]`
	)
	return {
		parts = #parts,
		pads = #pads,
		maxR = maxR,
		ring = ring,
		inModel = inModel / #parts,
	}
end

return function(t)
	local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
	local function map() -- fresh copy: the hub build mutates it
		return roblox.deserializeModel(fs.readFile("games/kite-rush/map/KiteRushMap.rbxm"))[1]
	end
	local stats = {}

	t.test("each place's spatial profile is measured and printed", function()
		for _, name in { "map", "hub", "afk", "dune" } do
			local roots = if name == "hub"
				then hub(config, map())
				elseif name == "afk" then afk(config)
				elseif name == "dune" then dune()
				else { map() }
			stats[name] = profile(name, roots)
			t.expect(stats[name].pads > 0, `{name} builds a world with spawn pads`)
		end
	end)

	t.test("every game reports its streaming settings", function()
		local tuned = 0
		for _, slug in fs.readDir("games") do -- readDir returns names sorted
			local block = string.match(fs.readFile(`games/{slug}/spec.yaml`), "streaming:%s*%b{}")
			tuned += if block then 1 else 0
			print(`STREAMCFG {slug} {block or "(engine defaults)"}`)
		end
		t.expect(tuned >= 1, "at least kite-rush tunes its streaming window")

		-- The pins: if one breaks, the radius decision needs a re-look, not a bigger number.
		-- AFK: the whole island fits inside even the smallest radius on the table.
		t.expect(stats.afk.maxR <= 64, `AFK island stays inside 64 studs`)
		-- Even a 2048-stud window sees a minority of the map — why StreamingEnabled is on.
		t.expect(stats.map.ring[6] / stats.map.parts < 0.5, "no window holds the map")
		-- The dune desert's tail reaches past 2 km (moons, dust storms).
		t.expect(stats.dune.maxR > 2000, "the dune footprint reaches past 2000")
		-- The map is modelled, not loose: modes like Atomic/Persistent have units to hang on.
		t.expect(stats.map.inModel >= 0.9, "the map's parts sit inside Models")
	end)
end
