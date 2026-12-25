--!strict
-- The grow template's world (#731), built from the spec at server start: a commons beside the
-- plots row with the spawn, a seed-shop stand that labels the cheapest seed, a sell cart and a
-- compost heap, all themed from spec.theme. Anchored parts only (no models
-- from the Creator Store), so it streams with StreamingEnabled. `rbx` holds the engine types:
-- the globals in game, @lune/roblox in tests.

local World = {}

World.PLAZA = 80 -- the commons' side length, one plot's width

function World.build(config: any, MapKit: any, rbx: any, parent: any): any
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

	local root = model("World", nil)
	-- The commons stay streamed in: the shop, the cart and the compost heap sit on it.
	local commons = model("Commons", root)
	commons.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local cx = -World.PLAZA / 2 - 40 -- one plot's width plus a path left of Plot1
	block(commons, "Ground", v(World.PLAZA, 2, World.PLAZA), at(cx, -1, 0), palette.ground)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(cx, 0.5, 0)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, commons
	local shop = model("SeedShop", commons)
	block(shop, "Counter", v(10, 3, 4), at(cx - 20, 1.5, -20), palette.ground)
	for side = -1, 1, 2 do
		block(shop, "Post", v(1, 8, 1), at(cx - 20 + side * 4.5, 4, -18), palette.ground)
	end
	local seed = config.seeds[1]
	label(
		block(shop, "Roof", v(12, 1, 6), at(cx - 20, 8.5, -19), palette.accent),
		`{seed.name}: {seed.cost} {config.coins}`
	)
	local cart = model("SellCart", commons)
	block(cart, "Bed", v(10, 1, 6), at(cx + 20, 2.5, 20), palette.primary)
	for side = -1, 1, 2 do
		local wheel =
			block(cart, "Wheel", v(2, 4, 4), at(cx + 20 + side * 5, 2, 20), palette.ground)
		wheel.Shape = rbx.Enum.PartType.Cylinder
	end
	label(
		block(cart, "Handle", v(6, 1, 1), at(cx + 28, 2.5, 20), palette.ground),
		`Sell {config.coins}`
	)
	local heap = model("CompostHeap", commons)
	local mound = block(heap, "Mound", v(8, 4, 8), at(cx - 20, 2, 20), palette.ground)
	mound.Material = rbx.Enum.Material.Ground
	label(block(heap, "Sign", v(1, 6, 1), at(cx - 20, 7, 20), palette.primary), "Compost")
	-- Per-player plot floors parent here (init.server's buildPlot).
	local plots = model("Plots", root)
	root.Parent = parent
	return { root = root, plots = plots, shop = shop }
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
