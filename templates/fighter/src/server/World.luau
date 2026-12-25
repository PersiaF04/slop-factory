--!strict
-- The fighter's world (#730), built from the spec at server start: a dojo courtyard with the
-- spawn, one training station per stat and the gear rack, a raid arena with the boss pedestal
-- up a ramp to the north and a roped duel ring to the east. Anchored parts only (no Creator Store models), so it streams with StreamingEnabled.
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
		block(ring, "Rope", v(0.4, 0.4, r.size), at(r.x + side * edge, 5, 0), palette.light)
	end

	root.Parent = parent
	return { root = root, stations = stations, pedestal = pedestal, ring = mat }
end

return World
