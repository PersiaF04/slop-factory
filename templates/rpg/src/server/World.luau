--!strict
-- The rpg's world (#735), built from the spec at server start: grass under every place the
-- spec names, a cobbled town square round the spawn with the quest board, and a figure for
-- each NPC (the server's prompts stand at the same spec origins). Anchored parts only (no
-- Creator Store models), so it streams with StreamingEnabled; the town stays streamed in.
-- `rbx` holds the engine types: the globals in game, @lune/roblox in tests.

local World = {}

World.THEME = { primary = "#4d7c0f", accent = "#facc15" } -- for a spec without one
World.TOWN = 44 -- the square's width round the spawn
World.CLEARING = 56 -- grass round each zone: its enemies stand in a ring 20 studs out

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
	root.Parent = parent
	return { root = root, spawn = spawn }
end

return World
