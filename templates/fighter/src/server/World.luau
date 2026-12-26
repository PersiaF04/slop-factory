--!strict
-- The fighter's world (#730), built from the spec at server start: a dojo courtyard with the
-- spawn, one training station per stat and the gear rack, a raid arena with the boss pedestal
-- up a ramp to the north, a roped duel ring up a walkway to the east, seeded lanterns and
-- rocks round the courtyard, and a sky per theme. Anchored parts only (no Creator Store
-- models), so it streams with StreamingEnabled.
-- `rbx` holds the engine types: the globals in game, @lune/roblox in tests.

local World = {}

World.DOJO = 120 -- courtyard width
World.ARENA = { z = -130, y = 12, radius = 40 }
World.RING = { x = 85, size = 30 }
World.THEME = { primary = "#1864ab", accent = "#ffd43b" } -- for a spec without one

function World.build(config: any, MapKit: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme or World.THEME)
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local function block(into: any, name: string, size: any, cf: any, rgb: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, cf
		part.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		part.TopSurface, part.BottomSurface =
			rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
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
			rbx.UDim2.fromScale(8, 2), v(0, on.Size.Y / 2 + 2, 0), 120
		local line = rbx.Instance.new("TextLabel")
		line.Size, line.BackgroundTransparency, line.TextScaled = rbx.UDim2.fromScale(1, 1), 1, true
		line.TextColor3, line.TextStrokeTransparency, line.Text = rbx.Color3.new(1, 1, 1), 0, text
		line.Parent, gui.Parent = gui, on
	end

	local root = model("World", nil)
	-- The courtyard stays streamed in: the first minute's steps happen at its stations.
	local dojo = model("Dojo", root)
	dojo.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	local half = World.DOJO / 2
	local floor = block(dojo, "Floor", v(World.DOJO, 2, World.DOJO), at(0, -1, 0), palette.light)
	floor.Material = rbx.Enum.Material.WoodPlanks
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.5, 35)
	spawn.Color = rbx.Color3.fromRGB(palette.accent[1], palette.accent[2], palette.accent[3])
	spawn.Neutral, spawn.Parent = true, dojo
	local stations = {}
	for i, stat in config.stats do
		local x = (i - (#config.stats + 1) / 2) * 22
		local station = model(`Train_{stat}`, dojo)
		stations[stat] = block(station, "Mat", v(12, 1, 12), at(x, 0.5, 5), palette.primary)
		block(station, "Post", v(2, 6, 2), at(x, 4, 0), palette.ground)
		local head = block(station, "Dummy", v(4, 4, 4), at(x, 9, 0), palette.accent)
		head.Shape = rbx.Enum.PartType.Ball
		label(head, stat)
	end
	local rack = model("GearRack", dojo)
	for side = -1, 1, 2 do
		block(rack, "Leg", v(1, 7, 1), at(-40 + side * 6, 3.5, 30), palette.ground)
	end
	block(rack, "Bar", v(14, 1, 1), at(-40, 7.5, 30), palette.accent)

	-- The raid arena: a raised round floor up a ramp, the boss pedestal at its heart.
	local arena = model("RaidArena", root)
	local a = World.ARENA
	local round =
		block(arena, "Floor", v(2, a.radius * 2, a.radius * 2), at(0, a.y - 1, a.z), palette.ground)
	round.Shape, round.CFrame =
		rbx.Enum.PartType.Cylinder, round.CFrame * rbx.CFrame.Angles(0, 0, math.pi / 2)
	round.Material = rbx.Enum.Material.Slate
	local from, to = v(0, 0, -half), v(0, a.y, a.z + a.radius)
	local ramp = (to - from).Magnitude
	block(
		arena,
		"Ramp",
		v(14, 1, ramp),
		rbx.CFrame.lookAt((from + to) / 2, to) * at(0, -0.5, 0),
		palette.light
	)
	local pedestal =
		block(arena, "BossPedestal", v(16, 4, 16), at(0, a.y + 2, a.z), palette.primary)
	pedestal.Material = rbx.Enum.Material.Neon
	label(pedestal, config.raids[1].name)

	-- The duel ring: a square mat, a post at each corner and a rope along each side.
	local ring = model("DuelRing", root)
	local r, edge = World.RING, World.RING.size / 2
	-- A short ramp from the courtyard's east edge up onto the mat.
	local near, far = v(half, 0, 0), v(r.x - edge, 1.5, 0)
	local walk = rbx.CFrame.lookAt((near + far) / 2, far) * at(0, -0.5, 0)
	block(ring, "Walkway", v(10, 1, (far - near).Magnitude), walk, palette.light)
	local mat = block(ring, "Ring", v(r.size, 1.5, r.size), at(r.x, 0.75, 0), palette.primary)
	for _, corner in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		block(
			ring,
			"Corner",
			v(1.5, 6, 1.5),
			at(r.x + corner[1] * edge, 4.5, corner[2] * edge),
			palette.accent
		)
	end
	for side = -1, 1, 2 do
		block(ring, "Rope", v(r.size, 0.4, 0.4), at(r.x, 5, side * edge), palette.light)
	end
	-- The west side, where the walkway arrives, stays open.
	block(ring, "Rope", v(0.4, 0.4, r.size), at(r.x + edge, 5, 0), palette.light)

	-- Lanterns and rocks round the courtyard, seeded by the slug: stable per game, never shared.
	local reserved = { { 0, 35 }, { -40, 30 }, { 0, -half }, { half, 0 } }
	for _, station in stations do
		table.insert(reserved, { station.CFrame.X, station.CFrame.Z })
	end
	local props = model("Props", dojo)
	local seed = MapKit.seed(config.slug or config.name)
	for _, p in MapKit.scatter(seed, { "Lantern", "Rock" }, 14, World.DOJO - 10, reserved, 12) do
		local turn = at(p.x, 0, p.z) * rbx.CFrame.Angles(0, math.rad(p.rotation), 0)
		if p.prop == "Lantern" then
			block(
				props,
				"LanternPost",
				v(1, 5 * p.scale, 1),
				turn * at(0, 2.5 * p.scale, 0),
				palette.ground
			)
			local glow = block(
				props,
				"Lantern",
				v(2, 2, 2) * p.scale,
				turn * at(0, 5.5 * p.scale, 0),
				palette.accent
			)
			glow.Material = rbx.Enum.Material.Neon
		else
			local rock =
				block(props, "Rock", v(4, 3, 4) * p.scale, turn * at(0, 1, 0), palette.ground)
			rock.Material = rbx.Enum.Material.Slate
		end
	end
	root.Parent = parent
	return { root = root, stations = stations, pedestal = pedestal, ring = mat }
end

-- Sky and light per theme: a bright day for a light primary colour, a dusk with stars for a
-- dark one, haze tinted from the theme and procedural clouds (no skybox assets to borrow).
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
	atmosphere.Color, atmosphere.Decay = tint(palette.light, 0.5), tint(palette.accent, 0.3)
	atmosphere.Parent = lighting
	if terrain then
		local clouds = rbx.Instance.new("Clouds")
		clouds.Cover, clouds.Density, clouds.Parent = preset.cover, 0.7, terrain
	end
end

return World
