--!strict
-- The tycoon's world (#737), built from the spec at server start: a ground plain under the
-- plot row, a spawn plaza with a notice board, a front walk per plot, seeded props, and a
-- sky and light preset per theme. Anchored parts only (no Creator Store models), so it
-- streams with StreamingEnabled. `rbx` holds the engine types (globals in game, @lune/roblox in tests).

local World = {}

World.PAD = 60 -- plaza width
World.PROPS = { "Mound", "Spire", "Boulder" } -- one part each, seeded per game
World.PROP_COUNT = 24

-- Sky and light per theme (the simulator's pattern, #723): a bright day for a light primary,
-- a dusk for a dark one, haze tinted from the theme and procedural clouds (no skybox assets).
World.SKY = {
	day = { clock = 14, brightness = 3, density = 0.3, haze = 1, cover = 0.55, stars = 0 },
	dusk = { clock = 18, brightness = 2, density = 0.4, haze = 2.5, cover = 0.7, stars = 3000 },
}

function World.preset(theme: { primary: string }): string
	local function channel(i: number): number
		return tonumber(string.sub(theme.primary, 2 + i * 2, 3 + i * 2), 16) :: number / 255
	end
	local luma = 0.299 * channel(0) + 0.587 * channel(1) + 0.114 * channel(2)
	return if luma >= 0.45 then "day" else "dusk"
end

-- `plotXs` are the plot origins' x positions (Rules.plotOrigin): the world grounds under them.
function World.build(config: any, plotXs: { number }, MapKit: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme or { primary = "#4dabf7", accent = "#ffd43b" })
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
	local mid = (plotXs[1] + plotXs[#plotXs]) / 2
	local span = plotXs[#plotXs] - plotXs[1] + 140 -- plot row plus margins

	local root = model("World", nil)
	block(root, "Ground", v(span, 2, 300), at(mid, -1.5, 40), palette.ground)

	-- The plaza stays streamed in: the spawn and the notice board are the first steps.
	local plaza = model("Plaza", root)
	plaza.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local cz = 130
	block(plaza, "Floor", v(World.PAD, 2, World.PAD), at(mid, -1, cz), palette.light)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame =
		"Spawn", true, v(8, 1, 8), at(mid, 0.5, cz)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, plaza
	local board = model("NoticeBoard", plaza)
	for side = -1, 1, 2 do
		block(board, "Post", v(1, 8, 1), at(mid + side * 4, 4, cz - 20), palette.ground)
	end
	block(board, "Panel", v(10, 5, 1), at(mid, 6, cz - 20), palette.primary)

	-- A front walk from each plot's near edge up to the plaza, so every owner has a path home.
	for index, x in plotXs do
		local walk = block(root, `Front{index}`, v(8, 1, 80), at(x, -0.5, 90), palette.light)
		walk.Material = rbx.Enum.Material.Pavement
	end

	-- Seeded props, kept clear of the plaza and every plot front; z maps onto the ground.
	local reserved = { { mid, cz } }
	for _, x in plotXs do
		table.insert(reserved, { x, 25 })
		table.insert(reserved, { x, 90 })
	end
	local props = model("Props", root)
	local shapes = {
		Mound = { size = v(14, 8, 14), y = -2, rgb = palette.ground, ball = true },
		Spire = { size = v(6, 18, 6), y = 7, rgb = palette.primary },
		Boulder = { size = v(6, 5, 6), y = 0, rgb = palette.light, ball = true },
	}
	local spots = MapKit.scatter(
		MapKit.seed(config.name or "tycoon"),
		World.PROPS,
		World.PROP_COUNT,
		span,
		reserved,
		30
	)
	for _, spot in spots do
		local shape = shapes[spot.prop]
		local z = -80 + (spot.z + span / 2) / span * 240
		local prop = block(
			props,
			spot.prop,
			shape.size * spot.scale,
			at(mid + spot.x, shape.y, z),
			shape.rgb
		)
		if shape.ball then
			prop.Shape = rbx.Enum.PartType.Ball
		end
	end
	root.Parent = parent
	return { root = root, plaza = plaza }
end

function World.sky(config: any, MapKit: any, rbx: any, lighting: any, terrain: any?)
	local theme = config.theme or { primary = "#4dabf7" }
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
