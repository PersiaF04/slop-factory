--!strict
-- The simulator's world (#723), built from the spec at server start: a spawn plaza with the
-- Train spot, the egg pedestal and the shop stand, then one area per zone, each further out and
-- higher than the last. Anchored parts only (no
-- models from the Creator Store), so it streams with StreamingEnabled. `rbx` holds the engine
-- types: the globals in game, @lune/roblox in tests.

local World = {}

World.STEP = { x = 150, y = 30 } -- each zone sits this much further out and higher
World.PAD = 80 -- zone platform width
World.PLAZA = 60
World.MATERIALS = { "Grass", "Slate", "Basalt", "Sand", "Glacier" } -- one look per zone, cycled

function World.build(config: any, MapKit: any, rbx: any, parent: any): any
	local palette = MapKit.palette(config.theme or { primary = "#4dabf7", accent = "#ffd43b" })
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
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		return m
	end
	local v, at = rbx.Vector3.new, rbx.CFrame.new

	local root = model("World", nil)
	-- The plaza stays streamed in: the HUD's first steps point at its stations.
	local plaza = model("Plaza", root)
	plaza.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	block(plaza, "Floor", v(World.PLAZA, 2, World.PLAZA), at(0, -1, 0), palette.light)
	local spawn = rbx.Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Size, spawn.CFrame = "Spawn", true, v(8, 1, 8), at(0, 0.5, 0)
	spawn.Color, spawn.Neutral, spawn.Parent = colour(palette.accent), true, plaza
	local trainSpot = block(plaza, "TrainSpot", v(12, 1, 12), at(-18, 0.5, 0), palette.primary)
	trainSpot.Material = rbx.Enum.Material.Neon
	block(plaza, "EggPedestal", v(6, 4, 6), at(18, 2, -12), palette.ground)
	local egg = block(plaza, "Egg", v(4, 5, 4), at(18, 6.5, -12), palette.accent)
	egg.Shape = rbx.Enum.PartType.Ball
	local shop = model("ShopStand", plaza)
	block(shop, "Counter", v(10, 3, 4), at(18, 1.5, 12), palette.ground)
	for side = -1, 1, 2 do
		block(shop, "Post", v(1, 8, 1), at(18 + side * 4.5, 4, 14), palette.ground)
	end
	block(shop, "Roof", v(12, 1, 6), at(18, 8.5, 13), palette.accent)

	local zones = model("Zones", root)
	local pads: { [string]: any } = {}
	local shades = { palette.primary, palette.ground, palette.light }
	local half = World.PAD / 2
	local previous = v(World.PLAZA / 2, 0, 0) -- where the last walkway left off
	for index, zone in config.zones do
		local area = model(zone.id, zones)
		area:SetAttribute("Zone", zone.id)
		local x, y =
			World.PLAZA / 2 + 40 + half + (index - 1) * World.STEP.x, (index - 1) * World.STEP.y
		local ground = block(
			area,
			"Ground",
			v(World.PAD, 2, World.PAD),
			at(x, y - 1, 0),
			shades[(index - 1) % 3 + 1]
		)
		ground.Material = rbx.Enum.Material[World.MATERIALS[(index - 1) % #World.MATERIALS + 1]]
		pads[zone.id] = ground
		-- A walkway up from the plaza or the last zone.
		local edge = v(x - half, y, 0)
		local length = (edge - previous).Magnitude
		block(
			area,
			"Walkway",
			v(8, 1, length),
			rbx.CFrame.lookAt((edge + previous) / 2, edge) * at(0, -0.5, 0),
			palette.light
		)
		previous = v(x + half, y, 0)
	end
	root.Parent = parent
	return { root = root, pads = pads }
end

return World
