--!strict
-- The obby's world (#732), built from the spec at server start: the climb's stage
-- platforms, a numbered checkpoint pad at each stage start and the finish, and seeded
-- scenery beside the jump corridor. Anchored parts only (no Creator Store models), so
-- it streams with StreamingEnabled. `rbx` holds the engine types: the globals in game,
-- @lune/roblox in tests. Gameplay wiring (Touched, spinner sweep) stays in the server.

local World = {}

World.THEME = { primary = "#845ef7", accent = "#ffa94d" } -- for a spec without one

-- Builds the "Course" folder: returns it plus the hazard, spinner and pad lists the
-- server wires into gameplay.
function World.build(config: any, Rules: any, Kit: any, MapKit: any, rbx: any, parent: any): any
	local v = rbx.Vector3.new
	local function vector(t: { number }): any
		return v(t[1], t[2], t[3])
	end
	local course = rbx.Instance.new("Folder")
	course.Name = "Course"
	local primary = rbx.Color3.fromHex(config.theme.primary)
	local hazards, spinners, pads = {}, {}, {}
	local total = #config.stages
	for index, parts in Rules.layout(config) do
		-- Harder bands drift from the theme colour toward a warning orange-red.
		local tint = primary:Lerp(rbx.Color3.fromHex("#e8590c"), (Rules.band(index, total) - 1) / 6)
		for _, part in parts do
			local platform = rbx.Instance.new("Part")
			platform.Anchored, platform.Color = true, tint
			platform.Size, platform.Position = vector(part.size), vector(part.offset)
			if part.kill then -- a hazard: touching it costs a death and the run back
				platform.Color, platform.Material =
					rbx.Color3.fromHex("#ff4d2e"), rbx.Enum.Material.Neon
				table.insert(hazards, platform)
			end
			if part.spin then
				table.insert(spinners, platform)
			end
			platform.Parent = course
		end
	end
	for _, checkpoint in Rules.checkpoints(config) do
		local pad = rbx.Instance.new("SpawnLocation")
		pad.Name, pad.Anchored, pad.Neutral = `Checkpoint{checkpoint.number}`, true, true
		pad.Size, pad.Position = vector({ 12, 1, 12 }), vector(checkpoint.position)
		pad.Color, pad.Enabled = rbx.Color3.fromHex(config.theme.accent), checkpoint.number == 1
		pad.Parent = course
		pads[checkpoint.number] = pad
	end
	-- Seeded scenery from the map kit, beside the course and out of the jump corridor.
	local scenery = Kit.scenery(config, MapKit)
	local light = scenery.colours.light
	for _, prop in scenery.props do
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide = prop.prop, true, false
		part.Size, part.Position = v(6, 6, 6) * prop.scale, v(prop.x, prop.y, prop.z)
		part.Color, part.Orientation =
			rbx.Color3.fromRGB(light[1], light[2], light[3]), v(0, prop.rotation, 0)
		part.Parent = course
	end
	course.Parent = parent
	return { root = course, hazards = hazards, spinners = spinners, pads = pads }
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
