--!strict
-- The rpg's world (#735), built from the spec at server start: grass under every place the
-- spec names, a cobbled town square round the spawn with the quest board, a figure for each
-- NPC, a wooded clearing per zone round its enemy ring, and a gate at each dungeon entrance
-- with its walled boss arena (the server's prompts stand at the same spec origins). Anchored
-- parts only (no Creator Store models), so it streams with StreamingEnabled; the town and the
-- arenas the server teleports players into stay streamed in.
-- `rbx` holds the engine types: the globals in game, @lune/roblox in tests.

local World = {}

World.THEME = { primary = "#4d7c0f", accent = "#facc15" } -- for a spec without one
World.TOWN = 44 -- the square's width round the spawn
World.CLEARING = 56 -- each zone's clearing: its enemies stand in a ring 20 studs out
World.ARENA = 72 -- a dungeon's arena floor, walled; the boss stands 24 studs in
World.MATERIALS = { "LeafyGrass", "Mud", "Sand", "Snow" } -- one look per zone, cycled
World.TREES = 8 -- per zone at most, seeded from the slug so every game's woods are its own

function World.build(config: any, MapKit: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme or World.THEME)
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local function colour(rgb: { number }): any
		return rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
	local function block(into: any, name: string, size: any, cf: any, rgb: { number }): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, cf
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
	local function label(on: any, text: string)
		local gui = rbx.Instance.new("BillboardGui")
		gui.Size, gui.StudsOffset, gui.MaxDistance =
			rbx.UDim2.fromScale(10, 2), v(0, on.Size.Y / 2 + 2, 0), 120
		local line = rbx.Instance.new("TextLabel")
		line.Size, line.BackgroundTransparency, line.TextScaled = rbx.UDim2.fromScale(1, 1), 1, true
		line.TextColor3, line.TextStrokeTransparency, line.Text = rbx.Color3.new(1, 1, 1), 0, text
		line.Parent, gui.Parent = gui, on
	end
	local function ground(p: { number }): any
		return v(p[1], 0, p[3])
	end

	local root = model("World", nil)
	-- Grass under the town, every clearing, NPC, pickup and dungeon gate.
	local lo, hi = v(-World.TOWN, 0, -World.TOWN), v(World.TOWN, 0, World.TOWN)
	local function cover(p: any, r: number)
		lo, hi = lo:Min(p - v(r, 0, r)), hi:Max(p + v(r, 0, r))
	end
	for _, zone in config.zones do
		cover(ground(zone.origin), World.CLEARING)
	end
	for _, list in { config.npcs, config.pickups, config.dungeons, { config.board } } do
		for _, place in list do
			cover(ground(place.origin), 24)
		end
	end
	local span = hi - lo
	local floor =
		block(root, "Ground", v(span.X, 2, span.Z), at((lo + hi) / 2 - v(0, 1, 0)), palette.ground)
	floor.Material = rbx.Enum.Material.Grass

	local town = model("Town", root)
	town.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	block(town, "Square", v(World.TOWN, 0.4, World.TOWN), at(0, 0.2, 0), palette.light).Material =
		rbx.Enum.Material.Cobblestone
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.9, 0)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, town
	-- The quest board: two posts, the notice board and a little roof, behind its prompt.
	local board = model("QuestBoard", town)
	local b = ground(config.board.origin) + v(0, 0, 3)
	for side = -1, 1, 2 do
		block(board, "Post", v(1, 8, 1), at(b + v(side * 4, 4, 0)), palette.ground).Material =
			rbx.Enum.Material.Wood
	end
	block(board, "Notices", v(8, 4, 0.5), at(b + v(0, 5, 0)), { 236, 224, 196 })
	label(
		block(board, "Roof", v(10, 1, 3), at(b + v(0, 8.5, 0)), palette.accent),
		config.board.name
	)

	local npcs = model("Npcs", root)
	for _, npc in config.npcs do
		local figure, p = model(npc.id, npcs), ground(npc.origin)
		block(figure, "Body", v(2, 3, 1.5), at(p + v(0, 1.5, 0)), palette.primary)
		local head =
			block(figure, "Head", v(1.6, 1.6, 1.6), at(p + v(0, 3.8, 0)), { 234, 196, 160 })
		head.Shape = rbx.Enum.PartType.Ball
		label(head, npc.name)
	end
	local zones = model("Zones", root)
	for index, zone in config.zones do
		local area, p = model(zone.id, zones), ground(zone.origin)
		area:SetAttribute("Zone", zone.id)
		local clearing = block(
			area,
			"Clearing",
			v(World.CLEARING, 0.2, World.CLEARING),
			at(p + v(0, 0.1, 0)),
			palette.light
		)
		clearing.Material = rbx.Enum.Material[World.MATERIALS[(index - 1) % #World.MATERIALS + 1]]
		-- Trees round the edge, never inside the spawn ring (20 studs out) where enemies stand.
		local trees = MapKit.scatter(
			MapKit.seed(`{config.slug}:{zone.id}`),
			{ "Tree" },
			World.TREES,
			World.CLEARING,
			{ { 0, 0 } },
			24
		)
		for _, tree in trees do
			local k, base = tree.scale, at(p + v(tree.x, 0, tree.z))
			block(area, "Trunk", v(1.5, 7, 1.5) * k, base * at(0, 3.5 * k, 0), palette.ground).Material =
				rbx.Enum.Material.Wood
			local crown =
				block(area, "Crown", v(8, 8, 8) * k, base * at(0, 9 * k, 0), palette.primary)
			crown.Shape, crown.Material = rbx.Enum.PartType.Ball, rbx.Enum.Material.Grass
		end
		label(clearing, zone.name)
	end

	local dungeons = model("Dungeons", root)
	for _, dungeon in config.dungeons do
		local keep, p = model(dungeon.id, dungeons), ground(dungeon.origin) + v(0, 0, 4)
		local gate = model("Gate", keep)
		for side = -1, 1, 2 do
			block(gate, "Tower", v(3, 12, 3), at(p + v(side * 5, 6, 0)), palette.ground).Material =
				rbx.Enum.Material.Slate
		end
		label(block(gate, "Lintel", v(13, 2, 3), at(p + v(0, 13, 0)), palette.accent), dungeon.name)
		local arena, a, half = model("Arena", keep), ground(dungeon.arena), World.ARENA / 2
		arena.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent -- players land in it
		block(arena, "Floor", v(World.ARENA, 2, World.ARENA), at(a - v(0, 1, 0)), palette.ground).Material =
			rbx.Enum.Material.Basalt
		for side = -1, 1, 2 do
			block(
				arena,
				"Wall",
				v(World.ARENA, 10, 2),
				at(a + v(0, 5, side * half)),
				palette.primary
			)
			block(
				arena,
				"Wall",
				v(2, 10, World.ARENA),
				at(a + v(side * half, 5, 0)),
				palette.primary
			)
		end
	end
	root.Parent = parent
	return { root = root, spawn = spawn }
end

-- Sky and light per theme: a warm afternoon for a light primary colour, a lantern-lit dusk
-- for a dark one, the haze tinted from the theme and procedural clouds (no skybox assets).
World.SKY = {
	day = {
		clock = 15,
		brightness = 2.6,
		density = 0.32,
		haze = 1.2,
		glare = 0.3,
		cover = 0.5,
		stars = 0,
	},
	dusk = {
		clock = 18.6,
		brightness = 1.6,
		density = 0.42,
		haze = 2.4,
		glare = 0.8,
		cover = 0.65,
		stars = 2500,
	},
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
	lighting.OutdoorAmbient = tint(palette.light, 0.55)
	local sky = rbx.Instance.new("Sky")
	sky.StarCount, sky.SunAngularSize, sky.MoonAngularSize, sky.Parent =
		preset.stars, 12, 9, lighting
	local atmosphere = rbx.Instance.new("Atmosphere")
	-- Decay (the accent tint away from the sun) only renders with Haze and Glare above 0.
	atmosphere.Density, atmosphere.Haze, atmosphere.Glare =
		preset.density, preset.haze, preset.glare
	atmosphere.Color, atmosphere.Decay = tint(palette.light, 0.45), tint(palette.accent, 0.3)
	atmosphere.Parent = lighting
	if terrain then
		local clouds = rbx.Instance.new("Clouds")
		clouds.Cover, clouds.Density, clouds.Parent = preset.cover, 0.6, terrain
	end
end

return World
