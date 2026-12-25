--!strict
-- The tame world (#736), built from the spec at server start: a camp south of the first zone
-- with the spawn, the creatures' den, the lure stall and a signpost, then one meadow per zone
-- on the server's zone origins (Rules.zoneOrigin), joined by bridges, each behind a gate with
-- its name.
-- Anchored parts only (no Creator Store models), so it streams with StreamingEnabled. `rbx`
-- holds the engine types: the globals in game, @lune/roblox in tests.

local World = {}

World.PAD = 80 -- meadow width; wild creatures spawn within WILD studs of its centre
World.WILD = 30
World.CAMP = 60
World.THEME = { primary = "#4c6ef5", accent = "#ffd43b" } -- for a spec without one
World.MATERIALS = { "Grass", "LeafyGrass", "Sand", "Snow", "Ground" } -- one look per zone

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
	end
	root.Parent = parent
	return { root = root, pads = pads, spawn = spawn }
end

return World
