--!strict
-- The raise world (#733), built from the spec at server start: a meadow with the spawn, the
-- creature's round pen in the middle, a pantry stand with one crate per care item, a wardrobe
-- rack with one hanger per accessory and the sanctuary hill that released creatures go to,
-- ringed by seeded trees and rocks (MapKit: each game its own), under a sky per theme.
-- Anchored parts only (no models from the Creator Store), so it streams with StreamingEnabled.
-- `rbx` holds the engine types: the globals in game, @lune/roblox in tests.

local World = {}

World.SIZE = 160 -- meadow width
World.PEN = 12 -- pen radius
World.SCENERY = 24 -- seeded trees and rocks
World.CLEAR = 18 -- studs between props and from stations: room for all 24 in any seed
World.STATIONS = {
	Pen = { 0, 0 },
	Pantry = { -28, -20 },
	Wardrobe = { 28, -20 },
	Sanctuary = { 0, -56 },
} :: { [string]: { number } }
World.SPAWN = { 0, 30 }

local function rgb(hex: string): { number }
	local out = {}
	for i = 0, 2 do
		table.insert(out, tonumber(string.sub(hex, 2 + i * 2, 3 + i * 2), 16) :: number)
	end
	return out
end

function World.build(config: any, MapKit: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme or { primary = "#e8590c", accent = "#74c0fc" })
	local v, at, Enum = rbx.Vector3.new, rbx.CFrame.new, rbx.Enum
	local function block(into: any, name: string, size: any, cf: any, colour: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, cf
		part.Color = rbx.Color3.fromRGB(colour[1], colour[2], colour[3])
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Parent = into
		return part
	end
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		return m
	end
	local function station(name: string, into: any): (any, number, number)
		local spot = World.STATIONS[name]
		return model(name, into), spot[1], spot[2]
	end

	local root = model("World", nil)
	local floor = block(root, "Meadow", v(World.SIZE, 2, World.SIZE), at(0, -1, 0), palette.ground)
	floor.Material = Enum.Material.Grass
	-- The stations stay streamed in: the HUD's care loop and first steps point at them.
	local stations = model("Stations", root)
	stations.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size = "Spawn", true, v(8, 1, 8)
	spawn.CFrame, spawn.Neutral = at(World.SPAWN[1], 0.5, World.SPAWN[2]), true
	spawn.Color, spawn.Parent = rbx.Color3.fromRGB(table.unpack(palette.accent)), stations

	local pen = station("Pen", stations)
	local disc =
		block(pen, "Floor", v(1, World.PEN * 2, World.PEN * 2), at(0, 0.5, 0), palette.light)
	disc.Shape, disc.CFrame =
		Enum.PartType.Cylinder, at(0, 0.5, 0) * rbx.CFrame.Angles(0, 0, math.pi / 2)
	for i = 1, 12 do
		local angle = i * math.pi / 6
		local x, z = math.cos(angle) * World.PEN, math.sin(angle) * World.PEN
		block(pen, "Post", v(1, 3, 1), at(x, 1.5, z), palette.accent)
	end

	local pantry, px, pz = station("Pantry", stations)
	block(pantry, "Counter", v(12, 3, 4), at(px, 1.5, pz), palette.ground)
	block(pantry, "Roof", v(14, 1, 6), at(px, 8.5, pz - 1), palette.accent)
	for side = -1, 1, 2 do
		block(pantry, "Post", v(1, 8, 1), at(px + side * 6, 4, pz - 2), palette.ground)
	end
	local crates = {}
	for i, item in config.items do
		local x = px + (i - (#config.items + 1) / 2) * 3.5
		local crate = block(pantry, item.id, v(2.5, 2.5, 2.5), at(x, 4.25, pz), palette.primary)
		crate:SetAttribute("Item", item.id)
		crates[item.id] = crate
	end

	local rack, wx, wz = station("Wardrobe", stations)
	block(rack, "Bar", v(12, 0.5, 0.5), at(wx, 6, wz), palette.ground)
	for side = -1, 1, 2 do
		block(rack, "Post", v(0.8, 6, 0.8), at(wx + side * 6, 3, wz), palette.ground)
	end
	local hangers = {}
	for i, accessory in config.accessories do
		local x = wx + (i - (#config.accessories + 1) / 2) * 3
		local hanger =
			block(rack, accessory.id, v(2, 3, 0.4), at(x, 4.25, wz), rgb(accessory.color))
		hanger:SetAttribute("Accessory", accessory.id)
		hangers[accessory.id] = hanger
	end

	local sanctuary, sx, sz = station("Sanctuary", stations)
	local hill = block(sanctuary, "Hill", v(30, 12, 30), at(sx, -2, sz), palette.light)
	hill.Shape, hill.Material = Enum.PartType.Ball, Enum.Material.Grass
	for side = -1, 1, 2 do
		block(sanctuary, "Pillar", v(1.5, 10, 1.5), at(sx + side * 5, 8, sz), palette.accent)
	end
	local glow = block(sanctuary, "Arch", v(12, 1.5, 1.5), at(sx, 13.5, sz), palette.accent)
	glow.Material = Enum.Material.Neon

	-- Seeded scenery: each game gets its own trees and rocks, clear of every station.
	local scenery = model("Scenery", root)
	local reserved: { { number } } = { World.SPAWN }
	for _, spot in World.STATIONS do
		table.insert(reserved, spot)
	end
	local props = MapKit.scatter(
		MapKit.seed(config.slug or "raise"),
		{ "Tree", "Rock" },
		World.SCENERY,
		World.SIZE - 20,
		reserved,
		World.CLEAR
	)
	for _, prop in props do
		local s, turn = prop.scale, rbx.CFrame.Angles(0, math.rad(prop.rotation), 0)
		if prop.prop == "Tree" then
			block(scenery, "Trunk", v(1.5, 6, 1.5) * s, at(prop.x, 3 * s, prop.z), palette.ground)
			local crown =
				block(scenery, "Crown", v(7, 7, 7) * s, at(prop.x, 8 * s, prop.z), palette.light)
			crown.Shape, crown.Material = Enum.PartType.Ball, Enum.Material.Grass
		else
			local rock = block(
				scenery,
				"Rock",
				v(4, 2.5, 3) * s,
				at(prop.x, 1, prop.z) * turn,
				palette.ground
			)
			rock.Material = Enum.Material.Slate
		end
	end
	root.Parent = parent
	return { root = root, crates = crates, hangers = hangers }
end

-- Sky and light per theme: a bright morning for a light primary colour, a sunset for a dark
-- one, the haze tinted from the theme and procedural clouds (no skybox assets).
World.SKY = {
	morning = { clock = 10, brightness = 3, density = 0.3, haze = 1, cover = 0.5, stars = 0 },
	sunset = { clock = 17.6, brightness = 2, density = 0.4, haze = 2, cover = 0.65, stars = 2000 },
}

function World.preset(theme: { primary: string }): string
	local c = rgb(theme.primary)
	local luma = (0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]) / 255
	return if luma >= 0.45 then "morning" else "sunset"
end

function World.sky(config: any, MapKit: any, rbx: any, lighting: any, terrain: any?)
	local theme = config.theme or { primary = "#e8590c", accent = "#74c0fc" }
	local preset, palette = World.SKY[World.preset(theme)], MapKit.palette(theme)
	local function tint(c: { number }, white: number): any
		return rbx.Color3.fromRGB(c[1], c[2], c[3]):Lerp(rbx.Color3.new(1, 1, 1), white)
	end
	lighting.ClockTime, lighting.Brightness = preset.clock, preset.brightness
	lighting.OutdoorAmbient = tint(palette.light, 0.6)
	local sky = rbx.Instance.new("Sky")
	sky.StarCount, sky.SunAngularSize, sky.Parent = preset.stars, 16, lighting
	local atmosphere = rbx.Instance.new("Atmosphere")
	atmosphere.Density, atmosphere.Haze = preset.density, preset.haze
	atmosphere.Color, atmosphere.Decay = tint(palette.light, 0.5), tint(palette.accent, 0.3)
	atmosphere.Parent = lighting
	if terrain then
		local clouds = rbx.Instance.new("Clouds")
		clouds.Cover, clouds.Density, clouds.Parent = preset.cover, 0.7, terrain
	end
end

return World
