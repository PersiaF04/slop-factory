-- Patchwork Sky (#981): the event's world plan is seeded, bounded, walkable and undoable.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Rules = require("../templates/simulator/src/shared/Rules")
local Patchwork = require("../templates/simulator/src/server/Patchwork")
local SkyQuilt = require("../templates/simulator/src/shared/SkyQuilt")

local CONFIG = {
	publish = { devPlaceId = 7, livePlaceId = 8 },
	event = { id = "tempest", currency = "Static", starts = 1000, ends = 2000, devAlways = true },
}
local NODES = {
	{ name = "Arcade", at = { x = 500, y = 100, z = 500 }, fixed = true },
	{ name = "1_Hub", at = { x = 0, y = 100, z = 300 } },
	{ name = "2_Cliffs", at = { x = 833, y = 150, z = -231 } },
	{ name = "3_Peak", at = { x = 2168, y = 235, z = 72 } },
}

-- A part's world box as { min, max } Vector3s, rotation and all.
local function box(part: any): (any, any)
	local cf, half = part.CFrame, part.Size / 2
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local function extent(axis: string): number
		return math.abs(r[axis]) * half.X + math.abs(u[axis]) * half.Y + math.abs(l[axis]) * half.Z
	end
	local reach = roblox.Vector3.new(extent("X"), extent("Y"), extent("Z"))
	return cf.Position - reach, cf.Position + reach
end

local function near(a: number, b: number): boolean -- engine floats are single precision
	return math.abs(a - b) < 1e-5
end

return function(t)
	t.test("no event, no window or no islands: nothing changes", function()
		t.expect(Patchwork.plan({}, Rules, 1500, 8, NODES) == nil, "no event block")
		t.expect(Patchwork.plan(CONFIG, Rules, 500, 8, NODES) == nil, "before the window")
		t.expect(Patchwork.plan(CONFIG, Rules, 1500, 8, {}) == nil, "no hand-built islands")
		t.expect(Patchwork.plan(CONFIG, Rules, 1500, 8, { NODES[1] }) == nil, "only fixed nodes")
		t.expect(Patchwork.plan(CONFIG, Rules, 99999, 7, NODES) ~= nil, "always on in Dev")
	end)

	t.test("the plan pulls each island in round the hub, seeded and levelled", function()
		local a = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		local b = Patchwork.plan(CONFIG, Rules, 1600, 8, NODES)
		t.expect(a.islands.Arcade == nil and a.islands["1_Hub"] == nil, "the plaza and hub stay")
		local hub = NODES[2].at
		for i = 3, #NODES do
			local node = NODES[i]
			local move, other = a.islands[node.name], b.islands[node.name]
			t.expect(
				move.shift.x == other.shift.x and move.shift.y == other.shift.y,
				`{node.name} seeded`
			)
			local lift = node.at.y + move.shift.y - hub.y
			t.expect(
				math.abs(lift) <= SkyQuilt.LIFT,
				`{node.name} lands on the hub's level: {lift}`
			)
			local x, z = node.at.x + move.shift.x, node.at.z + move.shift.z
			local out = math.sqrt((x - hub.x) ^ 2 + (z - hub.z) ^ 2)
			t.expect(out >= SkyQuilt.GAP - 1e-6, `{node.name} clears the hub: {out}`)
			local plaza = math.sqrt((x - 500) ^ 2 + (z - 500) ^ 2) - Patchwork.PLAZA
			t.expect(plaza >= SkyQuilt.GAP - 1e-6, `{node.name} clears the plaza: {plaza}`)
		end
		local far = math.sqrt(2168 ^ 2 + (72 - 300) ^ 2)
		local peak = a.islands["3_Peak"].shift
		local now = math.sqrt((2168 + peak.x) ^ 2 + (72 + peak.z - 300) ^ 2)
		t.expect(now < far / 4, `the far peak is pulled in close: {now}`)
	end)

	t.test("the plaza's zigzag seam joins the hub", function()
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		t.expect(#plan.seams == 1, "the plaza's seam, the rest are bridges")
		local seam = plan.seams[1]
		t.expect(#seam == Patchwork.SEGMENTS + 1, "a corner per plank end")
		t.expect(seam[1].x == 500 and seam[#seam].x == 0 and seam[#seam].y == 100, "plaza to hub")
		t.expect(Patchwork.walkable(seam), "every plank is a walkable slope")
		for _, bridge in plan.bridges do -- the islands here have no ground probe
			local echoes = string.sub(bridge.a, 1, 4) == "Echo"
				and string.sub(bridge.b, 1, 4) == "Echo"
			t.expect(echoes, `only the echoes' own discs are bridged: {bridge.a}, {bridge.b}`)
		end
		local stacked = {
			{ name = "Arcade", at = { x = 0, y = 400, z = 600 }, fixed = true },
			NODES[2],
			NODES[3],
		}
		t.expect(#Patchwork.plan(CONFIG, Rules, 1500, 8, stacked).seams == 0, "no wall of a seam")
		local steep = { { x = 0, y = 0, z = 0 }, { x = 10, y = 20, z = 0 } }
		t.expect(not Patchwork.walkable(steep) and Patchwork.walkable({ steep[1] }), "SLOPE")
	end)

	t.test("the watcher transforms once, then restores exactly when the event ends", function()
		local parts = { { CFrame = 1 }, { CFrame = 2 } }
		local built = 0
		local watch = Patchwork.watch(CONFIG, Rules, 8, {
			nodes = function()
				return NODES
			end,
			apply = function(_plan)
				built += 1
				local undo = Patchwork.save(parts, { "CFrame" })
				parts[1].CFrame, parts[2].CFrame = 10, 20
				return undo
			end,
		})
		watch.tick(500)
		t.expect(built == 0 and not watch.on(), "waits for the window")
		watch.tick(1500)
		watch.tick(1530)
		t.expect(built == 1 and watch.on() and parts[1].CFrame == 10, "transforms once")
		watch.tick(2000)
		t.expect(not watch.on() and parts[1].CFrame == 1 and parts[2].CFrame == 2, "restored")
	end)

	-- A small hand-built map: a hub of spawns, two islands, their ZoneSpawns out on the bridges
	-- (listed out of order), and the template's own tagged Spawn, which must not count.
	local function map(): (any, any)
		local new, v = roblox.Instance.new, roblox.Vector3.new
		local root, zones, bridges = new("Folder"), new("Folder"), new("Folder")
		zones.Name, bridges.Name, zones.Parent, bridges.Parent = "Zones", "Bridges", root, root
		local tagged = {}
		local function part(name: string, at: any, into: any, tag: string?): any
			local p = new("Part")
			p.Name, p.Size, p.CFrame, p.Parent = name, v(12, 1, 12), roblox.CFrame.new(at), into
			table.insert(tagged, { p, tag })
			return p
		end
		for i, node in NODES do
			local island = new("Model")
			island.Name, island.WorldPivot = node.name, roblox.CFrame.new(node.at.x, 0, node.at.z)
			island.Parent = if node.fixed then root else zones
			if i == 2 then
				part("Spawn", v(-10, 99.5, 300), island, "Spawn")
				part("Spawn", v(10, 99.5, 300), island, "Spawn")
			elseif i > 2 then
				part("Ground", v(node.at.x + 30, node.at.y, node.at.z), island)
			end
		end
		part("ZoneSpawn", v(2168, 234.5, 72), bridges, "ZoneSpawn"):SetAttribute("zone", 3)
		part("ZoneSpawn", v(833, 149.5, -231), bridges, "ZoneSpawn"):SetAttribute("zone", 2)
		part("Spawn", v(0, 0, 0), root.Arcade, "Spawn")
		return root,
			{
				GetTagged = function(_, tag: string)
					local found = {}
					for _, each in tagged do
						if each[2] == tag then
							table.insert(found, each[1])
						end
					end
					return found
				end,
			}
	end

	t.test("find reads the islands, in zone order, from the map's tags", function()
		local root, tags = map()
		local nodes, models =
			Patchwork.find(tags, roblox, root.Arcade, roblox.Vector3.new(500, 100, 500))
		t.expect(
			#nodes == 4 and nodes[1].name == "Arcade" and nodes[1].fixed,
			"arcade first, fixed"
		)
		t.expect(nodes[2].name == "1_Hub" and nodes[2].at.y == 100 and nodes[2].at.x == 0, "hub")
		t.expect(nodes[3].name == "2_Cliffs" and nodes[4].name == "3_Peak", "zone order")
		t.expect(nodes[3].at.x == 833 and nodes[3].at.y == 150, "anchored on its ZoneSpawn top")
		t.expect(#models["2_Cliffs"] == 2 and models.Arcade == nil, "its ZoneSpawn moves with it")
	end)

	-- The map's ground in a spec: a round 40 studs about any of the island's pads.
	local function probe(island: any, _height: number): (number, number) -> number?
		return function(x: number, z: number): number?
			for _, part in island:GetDescendants() do
				local p = part:IsA("BasePart") and part.CFrame.Position
				if p and (x - p.X) ^ 2 + (z - p.Z) ^ 2 <= 40 ^ 2 then
					return p.Y + 0.5
				end
			end
			return nil
		end
	end

	t.test("apply shifts islands and pivots, lays bridges, and undoes exactly", function()
		local root, tags = map()
		local nodes, models =
			Patchwork.find(tags, roblox, root.Arcade, roblox.Vector3.new(500, 100, 500), probe)
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, nodes)
		local parts, before, pivots = {}, {}, {}
		for _, island in root.Zones:GetChildren() do
			pivots[island.Name] = island.WorldPivot
		end
		for _, part in root:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
				table.insert(before, part.CFrame)
			end
		end
		local world, lighting = roblox.Instance.new("Folder"), roblox.Instance.new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		local undo = Patchwork.apply(plan, models, roblox, lighting, world)
		local air = lighting:FindFirstChildWhichIsA("Atmosphere")
		t.expect(air and near(air.Haze, 0.6) and near(air.Density, 0.22), "air made")
		local spawn = root.Zones["1_Hub"].Spawn
		t.expect(spawn.CFrame == before[table.find(parts, spawn)], "the hub holds the middle")
		local cliffs, shift = root.Zones["2_Cliffs"], plan.islands["2_Cliffs"].shift
		local moved = roblox.Vector3.new(shift.x, shift.y, shift.z)
		local ground = cliffs.Ground.CFrame.Position - roblox.Vector3.new(863, 150, -231)
		t.expect((ground - moved).Magnitude < 1e-3, "the island shifts whole")
		local pivot = cliffs.WorldPivot.Position - pivots["2_Cliffs"].Position
		t.expect((pivot - moved).Magnitude < 1e-3, "and its pivot, for the zone sky")
		local pad = cliffs:FindFirstChild("ZoneSpawn") -- out on its old route, now in its island
		local top = (pad.CFrame * roblox.CFrame.new(0, 0.5, 0)).Position
		t.expect(math.abs(top.Y - 150 - shift.y) < 1e-3, "Go lands on top")
		t.expect(root.Arcade.Spawn.CFrame.Position.Y == 0, "the template's world stays put")
		local planks, decks = {}, {}
		for _, part in world.PatchworkSky:GetChildren() do
			if part.Name == "Seam" or part.Name == "Bridge" then
				table.insert(if part.Name == "Seam" then planks else decks, part)
			end
		end
		t.expect(#planks == #plan.seams * Patchwork.SEGMENTS, `{#planks} seam planks`)
		t.expect(planks[1].Anchored and planks[1].CanCollide, "seams are walkable")
		t.expect(#plan.bridges >= 2 and #decks == #plan.bridges, `a deck per bridge: {#decks}`)
		for _, b in plan.bridges do
			local laid = false -- some deck's top meets both of its rims
			for _, deck in decks do
				local face, meets = deck.CFrame * roblox.CFrame.new(0, 0.5, 0), true
				for _, at in { b.from, b.to } do
					local off = face:PointToObjectSpace(roblox.Vector3.new(at.x, at.y, at.z))
					meets = meets and math.abs(off.X) + math.abs(off.Y) < 1e-3
				end
				laid = laid or (meets and deck.Anchored and deck.CanCollide)
			end
			t.expect(laid, `{b.a} to {b.b}: a walkable deck rim to rim`)
		end
		undo()
		for i, part in parts do
			t.expect(part.CFrame == before[i], `{part.Name} back exactly`)
		end
		for name, at in pivots do
			t.expect(root.Zones[name].WorldPivot == at, `{name}'s pivot back exactly`)
		end
		t.expect(world:FindFirstChild("PatchworkSky") == nil, "the stitches are gone")
		t.expect(lighting.ClockTime == 14 and #lighting:GetChildren() == 0, "the made air is gone")
	end)

	t.test("old routes and covered dressing step aside, then come back", function()
		local root, tags = map()
		local new, at = roblox.Instance.new, roblox.Vector3.new(500, 100, 500)
		local nodes = Patchwork.find(tags, roblox, root.Arcade, at)
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, nodes)
		local route, decor, c = new("Folder"), new("Folder"), plan.circles[1]
		route.Name, route.Parent, decor.Name, decor.Parent =
			"Route_1_2", root.Bridges, "Decor", root
		for i, spot in { { c.x, c.z }, { 9000, 9000 }, { 600, 600 } } do
			local prop = new("Part") -- under a patch, far off, and on the old route
			prop.CFrame = roblox.CFrame.new(spot[1], 0, spot[2])
			prop.Parent = if i == 3 then route else decor
		end
		local _, models, aside = Patchwork.find(tags, roblox, root.Arcade, at)
		local pad = root.Bridges:FindFirstChild("ZoneSpawn")
		local home, lighting = pad.Parent, new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		local undo = Patchwork.apply(plan, models, roblox, lighting, new("Folder"), aside)
		t.expect(route.Parent == nil and #decor:GetChildren() == 1, "the route and covered prop")
		t.expect(pad.Parent ~= home and pad:IsDescendantOf(root.Zones), "Go's pad rides along")
		t.expect(root.Arcade.Parent == root, "the template's world is never set aside")
		undo()
		t.expect(route.Parent == root.Bridges and #decor:GetChildren() == 2, "all back")
		t.expect(pad.Parent == home, "the pad back on its route")
	end)

	t.test("players ride their island as it fuses and comes apart; the stranded go home", function()
		local new = roblox.Instance.new
		local cliffs, other, sky = new("Model"), new("Model"), new("Folder")
		local ground, rock, deck = new("Part"), new("Part"), new("Part")
		ground.Parent, rock.Parent, deck.Parent = cliffs, other, sky
		local plan = { islands = { Cliffs = { shift = { x = 100, y = -50, z = 20 } } } }
		local models = { Cliffs = { cliffs } }
		local function player(on: any): any
			local me = { on = on, at = roblox.CFrame.new(1, 2, 3) }
			function me.GetPivot(_)
				return me.at
			end
			function me.PivotTo(_, to: any)
				me.at = to
			end
			return me
		end
		local rider, idle, bridged, flying = player(ground), player(rock), player(deck), player(nil)
		local everyone = { rider, idle, bridged, flying }
		local function under(character: any): any?
			return character.on
		end
		Patchwork.riders(plan, models, everyone, under)(roblox, 1)
		t.expect(rider.at.Position == roblox.Vector3.new(101, -48, 23), "carried out with it")
		t.expect(idle.at.Position == roblox.Vector3.new(1, 2, 3), "other ground stays")
		t.expect(bridged.at == flying.at, "no one else moves")
		local home = roblox.CFrame.new(0, 105, 300)
		Patchwork.riders(plan, models, everyone, under, sky)(roblox, -1, home)
		t.expect(rider.at.Position == roblox.Vector3.new(1, 2, 3), "and carried back exactly")
		t.expect(bridged.at == home and flying.at ~= home, "the stranded land at home")
	end)

	t.test("the ground probe casts straight down through the island's own solid parts", function()
		local cast = {}
		local world = {
			Raycast = function(_, from: any, down: any, params: any)
				cast = { from = from, down = down, params = params }
				return if from.X < 0
					then nil
					else { Position = roblox.Vector3.new(from.X, 97, from.Z) }
			end,
		}
		local island, rbx = roblox.Instance.new("Model"), table.clone(roblox) :: any
		rbx.RaycastParams = {
			new = function() -- Lune has no physics, so no RaycastParams
				return {}
			end,
		}
		local ground = Patchwork.raycaster(rbx, world)(island, 100)
		t.expect(ground(5, 6) == 97 and ground(-5, 6) == nil, "the hit's height, or open sky")
		t.expect(cast.from == roblox.Vector3.new(-5, 100 + Patchwork.PROBE, 6), "from above")
		t.expect(cast.down == roblox.Vector3.new(0, -2 * Patchwork.PROBE, 0), "straight down")
		local params = cast.params
		t.expect(
			params.RespectCanCollide and params.FilterType == roblox.Enum.RaycastFilterType.Include
		)
		t.expect(params.FilterDescendantsInstances[1] == island, "only that island")
	end)

	t.test("the storm swaps the sky's own Atmosphere and grade, then restores them", function()
		local c, plan =
			roblox.Color3, { islands = {}, seams = {}, chunks = {}, fortress = Patchwork.FORTRESS }
		local lighting, air = roblox.Instance.new("Lighting"), roblox.Instance.new("Atmosphere")
		lighting.ClockTime, lighting.Brightness, air.Density, air.Haze, air.Glare =
			14, 3, 0.25, 1, 0
		air.Color, air.Decay, air.Parent = c.new(1, 1, 1), c.new(0, 0, 1), lighting
		local undo = Patchwork.apply(plan, {}, roblox, lighting, roblox.Instance.new("Folder"))
		local grade = lighting:FindFirstChild("PatchworkGrade")
		-- The values follow Patchwork.SKY, brightened on Persia's ask (12-27).
		local sky = Patchwork.SKY
		t.expect(near(lighting.ClockTime, sky.lighting.ClockTime), "the sky's clock")
		t.expect(near(lighting.Brightness, sky.lighting.Brightness), "and brightness")
		t.expect(near(lighting.ExposureCompensation, sky.lighting.ExposureCompensation), "exposure")
		t.expect(near(air.Density, 0.22) and near(air.Haze, 0.6) and near(air.Glare, 0.2), "haze")
		t.expect(air.Color == c.fromRGB(214, 200, 255) and air.Decay == c.fromRGB(170, 240, 200))
		t.expect(grade and grade.TintColor == c.fromRGB(250, 248, 255), "graded violet")
		t.expect(near(grade.Contrast, 0.06) and near(grade.Saturation, 0.22), "contrast")
		undo()
		t.expect(lighting.ClockTime == 14 and lighting.Brightness == 3, "the day is back")
		t.expect(air.Density == 0.25 and air.Haze == 1 and air.Glare == 0, "its own air is back")
		t.expect(
			air.Color == c.new(1, 1, 1) and air.Decay == c.new(0, 0, 1) and air.Parent == lighting
		)
		t.expect(lighting:FindFirstChild("PatchworkGrade") == nil, "the grade is gone")
	end)

	t.test("a build that fails partway puts the islands back", function()
		local root, tags = map()
		local nodes, models = Patchwork.find(tags, roblox, nil, nil)
		local spawn = root.Zones["1_Hub"].Spawn
		local before = spawn.CFrame
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, nodes)
		plan.seams = { { { x = 0, y = 0, z = 0 }, false :: any } }
		local lighting = roblox.Instance.new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		t.expect(
			not pcall(
				Patchwork.apply,
				plan,
				models,
				roblox,
				lighting,
				roblox.Instance.new("Folder")
			)
		)
		t.expect(spawn.CFrame == before, "nothing left moved")
	end)

	t.test("the Sovereign's fortress floats over the hub, its deck clear for the raid", function()
		local plan = { islands = {}, seams = {}, chunks = {}, fortress = Patchwork.FORTRESS }
		local world, lighting = roblox.Instance.new("Folder"), roblox.Instance.new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		Patchwork.apply(plan, {}, roblox, lighting, world)
		local keep = world.PatchworkSky.SovereignFortress
		t.expect(keep:HasTag("SovereignFortress") and keep.Saucepan.Material.Name == "DiamondPlate")
		t.expect(keep.Keel.Material.Name == "CorrodedMetal", "rusted metal")
		t.expect(keep.ModelStreamingMode.Name == "Persistent", "seen from anywhere on the quilt")
		local centre = keep.WorldPivot.Position
		t.expect(centre == roblox.Vector3.new(0, 262, 300), "the raid centres on the deck's top")
		for _, part in keep:GetChildren() do
			local low, high = box(part)
			local dx = math.max(low.X - centre.X, centre.X - high.X, 0)
			local dz = math.max(low.Z - centre.Z, centre.Z - high.Z, 0)
			-- #1756: the keep grew 1.8x, and so did the clearing round the raid (36 -> 64.8)
			local clear = high.Y <= centre.Y + 1e-3 or math.sqrt(dx * dx + dz * dz) > 36 * 1.8
			t.expect(clear, `{part.Name} leaves 64.8 studs round the raid's boss and shields`)
		end
		t.expect(near(keep.Deck.Size.X, 198), "the raid's deck is 198 studs (110 grown 1.8x)")
	end)

	t.test("on the Kite Rush map, the chunks step down off the keep clear of every part", function()
		local config = luau.load(fs.readFile("games/kite-rush/Config.luau"))()
		local file = fs.readFile("games/kite-rush/map/KiteRushMap.rbxm")
		local shipped = roblox.deserializeModel(file)[1]
		for _, island in shipped.Zones:GetChildren() do
			island.WorldPivot = island.WorldPivotData -- Lune reads the saved pivot by this name
		end
		local tags = {
			GetTagged = function(_, tag: string)
				local found = {}
				for _, item in shipped:GetDescendants() do
					if item:HasTag(tag) then
						table.insert(found, item)
					end
				end
				return found
			end,
		}
		local nodes, models, aside =
			Patchwork.find(tags, roblox, nil, roblox.Vector3.new(500, 101, 500))
		t.expect(#nodes == 9, `the arcade and the 8 islands: {#nodes}`)
		local plan = Patchwork.plan(config, Rules, 0, config.publish.devPlaceId, nodes)
		local world, lighting = roblox.Instance.new("Folder"), roblox.Instance.new("Lighting")
		lighting.ClockTime, lighting.Brightness = 14, 3
		Patchwork.apply(plan, models, roblox, lighting, world, aside)
		t.expect(
			#shipped.Bridges:GetChildren() == 0,
			"every old route steps aside, its pad rides on"
		)
		local solid = {}
		for _, part in shipped:GetDescendants() do
			if part:IsA("BasePart") then
				local low, high = box(part)
				table.insert(solid, { low, high, part.CanCollide })
			end
		end
		local mapParts = #solid -- the grown keep (#1756) clears every solid map part (the hub's tower)
		for _, part in world.PatchworkSky.SovereignFortress:GetChildren() do
			local low, high = box(part)
			for k = 1, mapParts do
				local o = solid[k]
				local apart = not o[3] or o[2].X <= low.X or o[1].X >= high.X or o[2].Y <= low.Y
				apart = apart or o[1].Y >= high.Y or o[2].Z <= low.Z or o[1].Z >= high.Z
				t.expect(apart, `the keep's {part.Name} is clear of the map`)
			end
			table.insert(solid, { low, high })
		end
		for c, chunk in plan.chunks do
			local at = chunk.at
			t.expect(c == 1 or plan.chunks[c - 1].at.y > at.y, "each a step down")
			-- the chunk itself, and 10 studs of headroom to land in
			local low, high =
				roblox.Vector3.new(at.x - 18, at.y - 19, at.z - 18),
				roblox.Vector3.new(at.x + 18, at.y + 10, at.z + 18)
			for _, other in solid do
				local apart = other[2].X <= low.X or other[1].X >= high.X or other[2].Y <= low.Y
				apart = apart or other[1].Y >= high.Y or other[2].Z <= low.Z or other[1].Z >= high.Z
				t.expect(apart, `{chunk.look.kind} chunk is clear of the map`)
			end
		end
		local kinds, materials = {}, {}
		for _, chunk in world.PatchworkSky:GetChildren() do
			if chunk:HasTag("PatchworkChunk") then
				t.expect(chunk:FindFirstChild("Beacon") ~= nil, "every chunk has a Beacon")
				kinds[chunk:GetAttribute("kind")] = true
				materials[chunk.Patch.Material.Name] = true
			end
		end
		t.expect(
			kinds.Checker and kinds.Lava and kinds.Ice and kinds.Candy and kinds.Quilt,
			"5 worlds"
		)
		t.expect(materials.CrackedLava and materials.Ice and materials.Fabric, "mismatched")
	end)
end
