-- Patchwork Sky (#981): the event's world plan is seeded, bounded, walkable and undoable.
local roblox = require("@lune/roblox")
local Rules = require("../templates/simulator/src/shared/Rules")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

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

	t.test("the plan is deterministic and stays inside its bounds", function()
		local a = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		local b = Patchwork.plan(CONFIG, Rules, 1600, 8, NODES)
		t.expect(a.islands.Arcade == nil, "a fixed node never moves")
		for name, move in a.islands do
			local other = b.islands[name]
			t.expect(move.lift == other.lift and move.tilt.x == other.tilt.x, `{name} is seeded`)
			t.expect(math.abs(move.lift) <= 20, `{name} lift {move.lift}`)
			t.expect(math.abs(move.tilt.x) <= 10 and math.abs(move.tilt.z) <= 10, `{name} tilt`)
		end
		t.expect(a.islands["1_Hub"].lift ~= a.islands["2_Cliffs"].lift, "each its own lift")
	end)

	t.test("seams zigzag between neighbours and meet each island's moved anchor", function()
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, NODES)
		t.expect(#plan.seams == 3, "one seam per neighbouring pair")
		local seam = plan.seams[2]
		local hub, cliffs = plan.islands["1_Hub"], plan.islands["2_Cliffs"]
		t.expect(#seam == Patchwork.SEGMENTS + 1, "a corner per plank end")
		t.expect(seam[1].x == 0 and seam[1].y == 100 + hub.lift, "starts on the hub")
		t.expect(seam[#seam].y == 150 + cliffs.lift, "ends on the cliffs")
		t.expect(plan.seams[1][1].y == 100, "the arcade end stays put")
		for _, each in plan.seams do
			t.expect(Patchwork.walkable(each), "every plank is a walkable slope")
		end
		local stacked = { NODES[2], { name = "Above", at = { x = 0, y = 400, z = 300 } } }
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

	t.test("apply tilts each island about its anchor, stitches it, and undoes exactly", function()
		local root, tags = map()
		local nodes, models =
			Patchwork.find(tags, roblox, root.Arcade, roblox.Vector3.new(500, 100, 500))
		local plan = Patchwork.plan(CONFIG, Rules, 1500, 8, nodes)
		local parts, before = {}, {}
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
		t.expect(air and air.Haze == 3 and near(air.Density, 0.45), "air made")
		local hub, spawn = plan.islands["1_Hub"], root.Zones["1_Hub"].Spawn
		local reach = (spawn.CFrame.Position - roblox.Vector3.new(0, 100 + hub.lift, 300)).Magnitude
		t.expect(math.abs(reach - 10.0125) < 1e-3, "the hub turned about its anchor")
		local top = (root.Bridges:GetChildren()[2].CFrame * roblox.CFrame.new(0, 0.5, 0)).Position
		t.expect(math.abs(top.Y - 150 - plan.islands["2_Cliffs"].lift) < 1e-3, "Go lands on top")
		t.expect(root.Arcade.Spawn.CFrame.Position.Y == 0, "the template's world stays put")
		local planks = world.PatchworkSky:GetChildren()
		t.expect(#planks == #plan.seams * Patchwork.SEGMENTS, `{#planks} seam planks`)
		t.expect(planks[1].Anchored and planks[1].CanCollide, "seams are walkable")
		undo()
		for i, part in parts do
			t.expect(part.CFrame == before[i], `{part.Name} back exactly`)
		end
		t.expect(world:FindFirstChild("PatchworkSky") == nil, "the stitches are gone")
		t.expect(lighting.ClockTime == 14 and #lighting:GetChildren() == 0, "the made air is gone")
	end)

	t.test("the storm swaps the sky's own Atmosphere and grade, then restores them", function()
		local c, plan = roblox.Color3, { islands = {}, seams = {} }
		local lighting, air = roblox.Instance.new("Lighting"), roblox.Instance.new("Atmosphere")
		lighting.ClockTime, lighting.Brightness, air.Density, air.Haze, air.Glare =
			14, 3, 0.25, 1, 0
		air.Color, air.Decay, air.Parent = c.new(1, 1, 1), c.new(0, 0, 1), lighting
		local undo = Patchwork.apply(plan, {}, roblox, lighting, roblox.Instance.new("Folder"))
		local grade = lighting:FindFirstChild("PatchworkGrade")
		t.expect(lighting.ClockTime == 19.5 and near(lighting.Brightness, 1.6), "dusk")
		t.expect(near(air.Density, 0.45) and air.Haze == 3 and near(air.Glare, 0.4), "haze")
		t.expect(air.Color == c.fromRGB(150, 90, 205) and air.Decay == c.fromRGB(80, 210, 120))
		t.expect(grade and grade.TintColor == c.fromRGB(225, 205, 255), "graded violet")
		t.expect(near(grade.Contrast, 0.2) and near(grade.Saturation, 0.25), "contrast")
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
end
