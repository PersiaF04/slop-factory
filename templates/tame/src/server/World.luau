--!strict
-- The tame world (#736), built from the spec at server start: a camp south of the first zone
-- with the spawn, the creatures' den, the lure stall and a signpost, then one meadow per zone
-- on the server's zone origins (Rules.zoneOrigin), joined by bridges, each behind a gate with
-- its name and ringed by seeded scenery outside the square where wild creatures spawn.
-- Anchored parts only (no Creator Store models), so it streams with StreamingEnabled. `rbx`
-- holds the engine types: the globals in game, @lune/roblox in tests.

local World = {}

World.PAD = 80 -- meadow width; wild creatures spawn within WILD studs of its centre
World.WILD = 30
World.CAMP = 60
World.THEME = { primary = "#4c6ef5", accent = "#ffd43b" } -- for a spec without one
World.MATERIALS = { "Grass", "LeafyGrass", "Sand", "Snow", "Ground" } -- one look per zone
World.PROPS = { "Tree", "Rock", "Bush" } -- each zone's scenery, cycled
World.SCENERY = 12 -- props per zone, seeded from the game's name

function World.build(config: any, Rules: any, MapKit: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme or World.THEME)
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local function block(into: any, name: string, size: any, cf: any, rgb: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, cf
		part.Color, part.TopSurface =
			rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), rbx.Enum.SurfaceType.Smooth
		part.Parent = into
		return part
	end
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		return m
	end
	local function label(on: any, text: string)
		local gui = rbx.Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset, gui.MaxDistance =
			rbx.UDim2.fromScale(10, 3), v(0, on.Size.Y / 2 + 3, 0), 150
		local line = rbx.Instance.new("TextLabel")
		line.Size, line.BackgroundTransparency, line.TextScaled = rbx.UDim2.fromScale(1, 1), 1, true
		line.TextColor3, line.TextStrokeTransparency, line.Text = rbx.Color3.new(1, 1, 1), 0, text
		line.Parent, gui.Parent = gui, on
	end

	local root = model("World", nil)
	-- The camp stays streamed in: players spawn there and the first goal points north.
	local half, z = World.PAD / 2, -(World.PAD / 2 + 20 + World.CAMP / 2)
	local camp = model("Camp", root)
	camp.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	block(camp, "Floor", v(World.CAMP, 2, World.CAMP), at(0, 0, z), palette.light)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Neutral = "Spawn", true, true
	spawn.Size, spawn.CFrame, spawn.Color =
		v(8, 1, 8), at(0, 1.5, z), rbx.Color3.fromRGB(table.unpack(palette.accent))
	spawn.Parent = camp
	local den = model("Den", camp) -- a round hut of posts under a domed roof
	for i = 0, 5 do
		local angle = math.rad(i * 60)
		block(
			den,
			"Post",
			v(1, 7, 1),
			at(-18 + 6 * math.cos(angle), 4.5, z + 6 * math.sin(angle)),
			palette.ground
		)
	end
	local roof = block(den, "Roof", v(15, 15, 15), at(-18, 8, z), palette.primary)
	roof.Shape = rbx.Enum.PartType.Ball
	local stall = model("LureStall", camp)
	block(stall, "Counter", v(10, 3, 4), at(18, 2.5, z), palette.ground)
	local canopy = block(stall, "Canopy", v(12, 1, 6), at(18, 9, z + 1), palette.accent)
	for side = -1, 1, 2 do
		block(stall, "Post", v(1, 8, 1), at(18 + side * 5, 5, z + 3), palette.ground)
	end
	label(canopy, config.monetization.products[1].name)
	local sign = block(camp, "Signpost", v(1, 6, 1), at(0, 4, z + 20), palette.ground)
	label(sign, config.name)
	block(camp, "Path", v(8, 1, 20), at(0, 0.5, -(half + 10)), palette.ground) -- camp to zone 1

	local zones = model("Zones", root)
	local pads: { [string]: any } = {}
	for index, zone in config.zones do
		local origin = Rules.zoneOrigin(index)
		local x, zz = origin[1], origin[3]
		local area = model(zone.id, zones)
		area:SetAttribute("Zone", zone.id)
		local ground =
			block(area, "Ground", v(World.PAD, 2, World.PAD), at(x, 0, zz), palette.primary)
		ground.Material = rbx.Enum.Material[World.MATERIALS[(index - 1) % #World.MATERIALS + 1]]
		pads[zone.id] = ground
		-- Zone 1's gate faces the camp; every later one faces the bridge from the zone before.
		local gate = model("Gate", area)
		local gateAt = if index == 1
			then at(x, 0, zz - half + 1)
			else at(x - half + 1, 0, zz) * rbx.CFrame.Angles(0, math.rad(90), 0)
		for side = -1, 1, 2 do
			block(gate, "Pillar", v(2, 14, 2), gateAt * at(side * 6, 8, 0), palette.ground)
		end
		label(block(gate, "Arch", v(14, 2, 2), gateAt * at(0, 16, 0), palette.accent), zone.name)
		if index > 1 then
			local gap = x - half - (Rules.zoneOrigin(index - 1)[1] + half)
			block(area, "Bridge", v(gap, 1, 10), at(x - half - gap / 2, 0.5, zz), palette.light)
		end
		-- Seeded scenery in the ring between the wild square and the meadow's edge.
		local kind = World.PROPS[(index - 1) % #World.PROPS + 1]
		local seed = MapKit.seed(`{config.name}/{zone.id}`)
		local placed = 0
		for _, prop in MapKit.scatter(seed, { kind }, World.SCENERY * 4, World.PAD - 8, {}, 6) do
			local outside = math.max(math.abs(prop.x), math.abs(prop.z)) > World.WILD + 3
			if outside and placed < World.SCENERY then
				placed += 1
				local base = at(x + prop.x, 1, zz + prop.z)
					* rbx.CFrame.Angles(0, math.rad(prop.rotation), 0)
				local k = prop.scale
				if kind == "Tree" then
					block(area, "Trunk", v(1.5, 6, 1.5) * k, base * at(0, 3 * k, 0), palette.ground)
					block(area, "Crown", v(7, 7, 7) * k, base * at(0, 8 * k, 0), palette.light).Shape =
						rbx.Enum.PartType.Ball
				elseif kind == "Rock" then
					block(area, "Rock", v(5, 3, 4) * k, base * at(0, 1.5 * k, 0), palette.ground).Material =
						rbx.Enum.Material.Slate
				else
					local bush =
						block(area, "Bush", v(5, 5, 5) * k, base * at(0, 2 * k, 0), palette.light)
					bush.Shape, bush.Material = rbx.Enum.PartType.Ball, rbx.Enum.Material.LeafyGrass
				end
			end
		end
	end
	root.Parent = parent
	return { root = root, pads = pads, spawn = spawn }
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
