--!strict
-- Art-first worlds (#755): when a spec names `world.map`, the server loads that Model asset once,
-- hides its marker parts and parents it to Workspace as `Map`, and the template's primitive
-- world builder never runs. If the map fails to load or lacks a required marker, the template
-- builds its primitive world instead and the server warns once: a game never breaks.
-- Gameplay reads anchors through the returned Markers API either way (docs/art-worlds.md).
local Markers = require("./Markers")

export type Deps = {
	load: (assetId: number) -> any, -- InsertService:LoadAsset in game
	parent: any, -- Workspace
	new: (className: string) -> any, -- Instance.new
	warn: (string) -> (),
}

local ArtWorld = {}

-- The loaded map's markers, or nil (after one warning) when the template should build instead.
function ArtWorld.load(config: any, deps: Deps): (any?, any?)
	local assetId = config.world and config.world.map
	if type(assetId) ~= "number" then
		return nil
	end
	local ok, asset = pcall(deps.load, assetId)
	-- LoadAsset wraps the asset in a Model; the map is the Model inside it.
	local map = ok and asset and (asset:FindFirstChildWhichIsA("Model") or asset)
	if not map then
		deps.warn(`world.map {assetId} did not load ({asset}); building the primitive world`)
		return nil
	end
	local problems = Markers.validate(map, #(config.zones or {}))
	if #problems > 0 then
		local list = table.concat(problems, "; ")
		deps.warn(`world.map {assetId} is missing markers ({list}); building the primitive world`)
		return nil
	end
	local markers = Markers.fromMap(map)
	local spawn = markers.get("Spawn") :: any -- validate found it
	-- Players spawn on an enabled, neutral SpawnLocation, so add one there unless it is one.
	if not (spawn:IsA("SpawnLocation") and spawn.Enabled and spawn.Neutral) then
		local at = deps.new("SpawnLocation")
		at.Name, at.Anchored, at.Neutral, at.Transparency = "SpawnPoint", true, true, 1
		at.CanCollide, at.CFrame = false, markers.cframe("Spawn")
		at.Parent = map
	end
	Markers.hide(map)
	map.Name, map.Parent = "Map", deps.parent
	return markers, map
end

-- The world's markers: the spec's map when it is usable, else `build()`, the template's own.
function ArtWorld.world(config: any, deps: Deps, build: () -> any): any
	return ArtWorld.load(config, deps) or build()
end

-- Builds the world off the main thread (`spawn` is task.spawn), so LoadAsset never delays the
-- remotes made after it. Characters wait until the world stands, then everyone already in
-- the server spawns. Returns a getter for the markers: nil until the world is ready.
function ArtWorld.start(config: any, deps: Deps, players: any, spawn: any, build: () -> any)
	local markers = nil
	players.CharacterAutoLoads = false
	spawn(function()
		markers = ArtWorld.world(config, deps, build)
		players.CharacterAutoLoads = true
		for _, player in players:GetPlayers() do
			if not player.Character then -- one who left mid-loop raises: skip them, not the rest
				pcall(player.LoadCharacter, player)
			end
		end
	end)
	return function(): any?
		return markers
	end
end

-- Where EnterZone lands a player in the zone with spec id `id`: its ZoneSpawn marker's CFrame.
function ArtWorld.landing(markers: any?, zones: { any }, id: string): any?
	for index, zone in zones do
		if zone.id == id then
			return markers and markers.cframe("ZoneSpawn", index)
		end
	end
	return nil
end

return ArtWorld
