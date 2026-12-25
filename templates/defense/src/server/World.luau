--!strict
-- The defence's world (#729), built from the spec at server start: the kit's ground and
-- winding path, a portal where the enemies pour in, the gate they march on, a pad per build
-- spot, seeded scenery, and a sky and light preset per theme. Anchored parts only (no
-- Creator Store models), so it streams with StreamingEnabled.

local World = {}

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

-- `layout` is Kit.layout(config, MapKit): ground centre/size, path tiles, build spots, props.
function World.build(config: any, layout: any, MapKit: any, rbx: any, parent: any): any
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
	local v, at = rbx.Vector3.new, rbx.CFrame.new

	local root = rbx.Instance.new("Model")
	root.Name = "World"
	block(
		root,
		"Ground",
		v(layout.ground.size, 1, layout.ground.size),
		at(layout.ground.x, -1, layout.ground.z),
		layout.ground.colour
	)

	local path = rbx.Instance.new("Folder")
	path.Name, path.Parent = "Path", root
	for index, tile in layout.path.tiles do
		block(path, `Tile{index}`, v(4, 0.2, 4), at(tile[1], -0.4, tile[2]), layout.path.colour)
	end

	-- The portal at the path's head and the gate at its end are the match's two anchors.
	local first, last = layout.path.tiles[1], layout.path.tiles[#layout.path.tiles]
	local portal = rbx.Instance.new("Model")
	portal.Name, portal.Parent = "Portal", root
	block(portal, "Ring", v(8, 10, 1), at(first[1], 5, first[2] - 3), layout.propColour)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame =
		"Spawn", true, v(8, 1, 8), at(first[1], 0.5, first[2] + 40)
	spawn.Neutral, spawn.Parent = true, portal
	local gate = rbx.Instance.new("Model")
	gate.Name, gate.Parent = "Gate", root
	block(gate, "TowerLeft", v(4, 14, 4), at(last[1] - 5, 7, last[2]), layout.propColour)
	block(gate, "TowerRight", v(4, 14, 4), at(last[1] + 5, 7, last[2]), layout.propColour)
	block(gate, "Arch", v(14, 4, 4), at(last[1], 13, last[2]), layout.path.colour)
	for index, spot in layout.spots.points do -- a pad per build spot
		block(root, `Spot{index}`, v(6, 0.5, 6), at(spot[1], 0.25, spot[2]), layout.spots.colour)
	end

	local props = rbx.Instance.new("Folder")
	props.Name, props.Parent = "Props", root
	for _, prop in layout.props do
		block(props, prop.prop, v(3, 4, 3) * prop.scale, at(prop.x, 1.5, prop.z), layout.propColour)
	end
	root.Parent = parent
	return { root = root, portal = portal, gate = gate }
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
