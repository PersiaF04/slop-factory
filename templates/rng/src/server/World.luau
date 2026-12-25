--!strict
-- The rng's world (#734), built from the spec at server start: a spawn plaza, the roll
-- shrine the Roll button stands in for, one crystal per rarity in an arc behind it and
-- seeded scenery on the plaza edge. Anchored parts only (no Creator Store models), so
-- it streams with StreamingEnabled. `rbx` holds the engine types: the globals in game,
-- @lune/roblox in tests.

local World = {}

World.THEME = { primary = "#7048e8", accent = "#63e6be" } -- for a spec without one
World.PLAZA = 64
World.PROPS = { "wisp_rock", "glow_mushroom", "moon_crystal", "firefly_jar" }

-- Builds the "World" model: plaza floor, spawn, shrine, a crystal per rarity, scatter.
function World.build(config: any, MapKit: any, rbx: any, parent: any): any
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
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		return m
	end
	local v, at = rbx.Vector3.new, rbx.CFrame.new

	local root = model("World", nil)
	local plaza = model("Plaza", root)
	plaza.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	block(plaza, "Floor", v(World.PLAZA, 2, World.PLAZA), at(0, -1, 0), palette.ground)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.5, 14)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, plaza

	-- The shrine the player faces: pedestal, then the roll orb that answers the button.
	local shrine = model("Shrine", plaza)
	block(shrine, "Pedestal", v(8, 4, 8), at(0, 2, -18), palette.ground)
	local orb = block(shrine, "RollOrb", v(5, 5, 5), at(0, 7.5, -18), palette.accent)
	orb.Shape, orb.Material = rbx.Enum.PartType.Ball, rbx.Enum.Material.Neon
	local light = rbx.Instance.new("PointLight")
	light.Color, light.Range, light.Parent = colour(palette.accent), 20, orb

	-- One crystal per rarity in an arc behind the shrine: the collection made solid.
	local crystals = model("Rarities", plaza)
	local rarities = config.collection.rarities
	for index, rarity in rarities do
		local angle = math.pi * (index - 1) / math.max(#rarities - 1, 1) - math.pi / 2
		local x, z = -math.sin(angle) * 24, -18 - math.cos(angle) * 18
		local crystal = block(
			crystals,
			`Crystal_{rarity.name}`,
			v(3, 5 + index, 3),
			at(x, (5 + index) / 2 - 0.5, z) * rbx.CFrame.Angles(0, angle, math.pi / 6),
			palette.light
		)
		crystal.Color = colour(palette.light):Lerp(
			colour(palette.accent),
			(index - 1) / math.max(#rarities - 1, 1)
		)
		crystal.Material = rbx.Enum.Material.Glass
	end

	-- Seeded props on the plaza edge, clear of the spawn-to-shrine line.
	local raw = MapKit.scatter(
		MapKit.seed(config.slug or config.name),
		World.PROPS,
		12,
		World.PLAZA + 40,
		{ { 0, 0 }, { 0, -18 }, { 0, 14 } },
		10
	)
	local scenery = model("Scenery", root)
	for _, prop in raw do
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide = prop.prop, true, false
		part.Size, part.Position = v(5, 5, 5) * prop.scale, v(prop.x, 2, prop.z)
		part.Color, part.Orientation = colour(palette.light), v(0, prop.rotation, 0)
		part.Parent = scenery
	end
	root.Parent = parent
	return { root = root, plaza = plaza }
end

-- Sky and light per theme: a bright day for a light primary colour, a dusk for a dark
-- one, with the haze tinted from the theme and procedural clouds (no skybox assets).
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

return World
