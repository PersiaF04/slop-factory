--!strict
-- ZoneWorld (#1756): the generated zones' islands (shared/ZoneGen), built lazily near the
-- farthest zone anyone owns. Each is an Atomic Model, so it streams in whole: a grass disc in
-- its biome's hue mixed with its tint over the map's cliff dressing (IslandDress), a gate on
-- the rim (GateWorld: GateMount draws its price card), a pedestal for its biome's egg, a
-- Landing for travel and the islets from the zone before. A landmark is bigger, with a spire.
-- With World.build's prop builders (`dress`), each island wears its theme's kit (ZoneKit).
local ZoneGen = if game
	then require(game:GetService("ReplicatedStorage").Simulator.ZoneGen)
	else require("../shared/ZoneGen")
local ZoneTheme = if game
	then require(game:GetService("ReplicatedStorage").Simulator.ZoneTheme)
	else require("../shared/ZoneTheme")
local Theme = if game
	then require(game:GetService("ReplicatedStorage").Simulator.Theme)
	else require("../shared/Theme")
local GateWorld = require("./GateWorld")
local IslandDress = require("./IslandDress")
local ZoneKit = require("./ZoneKit")

local ZoneWorld = {}

ZoneWorld.AHEAD = 2 -- locked zones built (and shown) past the farthest one owned
ZoneWorld.BEHIND = 3 -- owned zones built behind it; older ones build when someone travels there
ZoneWorld.RADIUS = { zone = 60, landmark = 100, islet = 14 } -- grass disc radii, in studs
ZoneWorld.SAMPLES = { zone = 16, landmark = 24 } -- cliff slabs round the rim (IslandDress)

local function block(rbx: any, into: any, name: string, size: any, at: any, hex: string): any
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
	p.Color, p.Parent = rbx.Color3.fromHex(hex), into
	return p
end

-- A grass disc with its top at y (a cylinder's axis is its X, so it is stood up).
local function disc(rbx: any, into: any, x: number, y: number, z: number, r: number, hex: string)
	local at = rbx.CFrame.new(x, y - 2, z) * rbx.CFrame.Angles(0, 0, math.pi / 2)
	local p = block(rbx, into, "Grass", rbx.Vector3.new(4, r * 2, r * 2), at, hex)
	p.Shape, p.Material = rbx.Enum.PartType.Cylinder, rbx.Enum.Material.Grass
	return p
end

-- One zone's island as a Model in `parent`, dressed with its kit when `dress` is given.
function ZoneWorld.island(config: any, zone: any, rbx: any, MapKit: any, parent: any, dress: any?)
	local model = rbx.Instance.new("Model")
	model.Name, model.ModelStreamingMode = zone.id, rbx.Enum.ModelStreamingMode.Atomic
	model:SetAttribute("Zone", zone.id)
	local hue = Theme.mix(ZoneTheme.hue(config, zone.biome), ZoneTheme.hue(config, zone.tint), 0.35)
	local r = if zone.landmark then ZoneWorld.RADIUS.landmark else ZoneWorld.RADIUS.zone
	local top = zone.y
	disc(rbx, model, zone.x, top, zone.z, r, hue)
	local random = MapKit.random(MapKit.seed(`{config.slug or config.name}/{zone.id}`))
	local discs = { { x = zone.x, z = zone.z, top = top, radius = r } }
	local samples = if zone.landmark then ZoneWorld.SAMPLES.landmark else ZoneWorld.SAMPLES.zone
	IslandDress.build(IslandDress.plan(discs, {}, random, samples), rbx, model)
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local landing = block(rbx, model, "Landing", v(8, 1, 8), at(zone.x, top + 0.5, zone.z), hue)
	landing.Transparency, landing.CanCollide = 1, false
	model.PrimaryPart = landing
	-- The gate on the rim, its LookVector across the island; the pedestal off to one side.
	local angle = random() * 2 * math.pi
	local rim = v(zone.x + math.cos(angle) * (r - 10), top, zone.z + math.sin(angle) * (r - 10))
	local foot = rbx.CFrame.lookAt(rim, v(zone.x, top, zone.z))
	GateWorld.gate(rbx, Theme, model, zone.id, foot, hue)
	local side = foot * at(r * 0.45, 0, -r * 0.4)
	local pedestal =
		block(rbx, model, "EggPedestal", v(6, 4, 6), side * at(0, 2, 0), Theme.base.kraft)
	pedestal:SetAttribute("Egg", zone.biome) -- its biome's egg table (Rules.eggFor)
	local shell = block(rbx, model, "Egg", v(4, 5, 4), side * at(0, 6.5, 0), Theme.base.premium)
	shell.Shape = rbx.Enum.PartType.Ball
	local egg = side.Position - v(zone.x, top, zone.z)
	local reserved = { { 0, 0 }, { rim.X - zone.x, rim.Z - zone.z }, { egg.X, egg.Z } }
	if dress then -- its theme's kit (ZoneKit), stood by World's own prop builders
		for _, prop in ZoneKit.plan(config, zone, MapKit, r, reserved) do
			local base = at(zone.x + prop.x, top, zone.z + prop.z)
			local turn = rbx.CFrame.Angles(0, math.rad(prop.rotation), 0)
			dress[prop.prop](model, base * turn, prop.scale)
		end
	end
	if zone.landmark then -- a spire a long way off reads as a boss island
		local spire = block(rbx, model, "Spire", v(10, 90, 10), at(zone.x, top + 45, zone.z), hue)
		spire.Material, spire.CanCollide = rbx.Enum.Material.Neon, false
	end
	for i, w in zone.waystations do
		disc(rbx, model, w.x, w.y, w.z, ZoneWorld.RADIUS.islet, Theme.base.paper).Name = `Islet{i}`
	end
	model.Parent = parent
	return model
end

-- The SkyZones folder in `parent`. ensure(top) builds the generated zones from top - BEHIND
-- to top + AHEAD not built yet (none at or before the spec's last) and returns how many are
-- built; landing(id) builds that one zone if it must and returns its Landing CFrame.
function ZoneWorld.start(config: any, rbx: any, MapKit: any, parent: any, dress: any?): any
	local root = rbx.Instance.new("Folder")
	root.Name, root.Parent = "SkyZones", parent
	local built, made, count = {}, 0, #config.zones
	local function build(n: number): any
		if not built[n] then
			local zone = ZoneGen.zone(config, n) :: any
			built[n], made = ZoneWorld.island(config, zone, rbx, MapKit, root, dress), made + 1
		end
		return built[n]
	end
	local function ensure(top: number): number
		local last = math.min(top + ZoneWorld.AHEAD, ZoneGen.MAX)
		for n = math.max(count + 1, top - ZoneWorld.BEHIND), last do
			build(n)
		end
		return made
	end
	local function landing(id: string): any?
		local n = ZoneGen.number(config, id)
		return if n and n > count then build(n).Landing.CFrame else nil
	end
	return { root = root, ensure = ensure, landing = landing }
end

return table.freeze(ZoneWorld)
