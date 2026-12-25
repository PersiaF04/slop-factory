--!strict
-- The collector template's world (#728), built from the spec at server start: a spawn plaza
-- and the conveyor the characters ride in on, running the length of the base row on the
-- walkway (Kit clears props there), all themed from spec.theme. Base pads join it under
-- World.Bases per player. Anchored parts only (no models from the Creator Store), so it
-- streams with StreamingEnabled. `rbx` holds the engine types: the globals in game,
-- @lune/roblox in tests.

local World = {}

World.WALKWAY = 30 -- the belt's line, in front of the bases (Kit's walkway)
World.BELT = { w = 10, h = 1 } -- conveyor width and height

function World.build(config: any, MapKit: any, layout: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme)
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

	local last = layout.pads[#layout.pads]
	local startX, endX = -50, last.x + 50
	local length = endX - startX
	local midX, line = (startX + endX) / 2, World.WALKWAY

	local root = model("World", nil)
	-- The belt stays streamed in: the HUD's first buys come off it.
	local belt = model("Belt", root)
	belt.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local bed = block(
		belt,
		"Belt",
		v(length, World.BELT.h, World.BELT.w),
		at(midX, 0.5, line),
		palette.ground
	)
	bed.Material = rbx.Enum.Material.Slate
	for side = -1, 1, 2 do
		block(
			belt,
			"Rail",
			v(length, 1, 1),
			at(midX, 1, line + side * (World.BELT.w / 2 + 0.5)),
			palette.primary
		)
	end
	local plaza = model("Plaza", root)
	plaza.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	block(plaza, "Floor", v(50, 2, 50), at(startX - 30, -1, line), palette.ground)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame =
		"Spawn", true, v(8, 1, 8), at(startX - 30, 0.5, line)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, plaza
	label(
		block(plaza, "Sign", v(2, 10, 1), at(startX - 40, 5, line + 8), palette.primary),
		config.name
	)
	-- Per-player base pads parent here (init.server's PlayerAdded).
	local bases = model("Bases", root)
	root.Parent = parent
	return { root = root, bases = bases, belt = bed }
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
	local theme = config.theme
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
