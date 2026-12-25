--!strict
-- The simulator's world (#723), built from the spec at server start: a spawn plaza with the
-- Train spot, the egg pedestal and the shop stand, then one area per zone, each further out and
-- higher than the last, behind a gate that shows its unlock cost. Anchored parts only (no
-- models from the Creator Store), so it streams with StreamingEnabled. `rbx` holds the engine
-- types: the globals in game, @lune/roblox in tests.

local World = {}

World.STEP = { x = 150, y = 30 } -- each zone sits this much further out and higher
World.PAD = 80 -- zone platform width
World.PLAZA = 60
World.THEME = { primary = "#4dabf7", accent = "#ffd43b" } -- for a spec without one
World.MATERIALS = { "Grass", "Slate", "Basalt", "Sand", "Glacier" } -- one look per zone, cycled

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
	local v, at = rbx.Vector3.new, rbx.CFrame.new

	local root = model("World", nil)
	-- The plaza stays streamed in: the HUD's first steps point at its stations.
	local plaza = model("Plaza", root)
	plaza.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	block(plaza, "Floor", v(World.PLAZA, 2, World.PLAZA), at(0, -1, 0), palette.light)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.5, 0)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, plaza
	local trainSpot = block(plaza, "TrainSpot", v(12, 1, 12), at(-18, 0.5, 0), palette.primary)
	trainSpot.Material = rbx.Enum.Material.Neon
	label(trainSpot, config.train.currency)
	local pedestal = block(plaza, "EggPedestal", v(6, 4, 6), at(18, 2, -12), palette.ground)
	local egg = block(plaza, "Egg", v(4, 5, 4), at(18, 6.5, -12), palette.accent)
	egg.Shape = rbx.Enum.PartType.Ball
	label(pedestal, `{config.egg.name}: {config.egg.cost} {config.egg.currency}`)
	local shop = model("ShopStand", plaza)
	block(shop, "Counter", v(10, 3, 4), at(18, 1.5, 12), palette.ground)
	for side = -1, 1, 2 do
		block(shop, "Post", v(1, 8, 1), at(18 + side * 4.5, 4, 14), palette.ground)
	end
	label(block(shop, "Roof", v(12, 1, 6), at(18, 8.5, 13), palette.accent), config.name)

	local zones = model("Zones", root)
	local pads: { [string]: any } = {}
	local shades = { palette.primary, palette.ground, palette.light }
	local half = World.PAD / 2
	local previous = v(World.PLAZA / 2, 0, 0) -- where the last walkway left off
	for index, zone in config.zones do
		local area = model(zone.id, zones)
		area:SetAttribute("Zone", zone.id)
		local x, y =
			World.PLAZA / 2 + 40 + half + (index - 1) * World.STEP.x, (index - 1) * World.STEP.y
		local ground = block(
			area,
			"Ground",
			v(World.PAD, 2, World.PAD),
			at(x, y - 1, 0),
			shades[(index - 1) % 3 + 1]
		)
		ground.Material = rbx.Enum.Material[World.MATERIALS[(index - 1) % #World.MATERIALS + 1]]
		pads[zone.id] = ground
		-- A walkway up from the plaza or the last zone, then the gate at this zone's edge.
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
		local gate = model("Gate", area)
		for side = -1, 1, 2 do
			block(gate, "Pillar", v(2, 14, 2), at(x - half + 1, y + 7, side * 6), palette.ground)
		end
		local arch = block(gate, "Arch", v(2, 2, 14), at(x - half + 1, y + 15, 0), palette.accent)
		label(
			arch,
			if zone.cost > 0 then `{zone.name}: {zone.cost} {config.train.currency}` else zone.name
		)
	end
	root.Parent = parent
	return { root = root, pads = pads }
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

return World
