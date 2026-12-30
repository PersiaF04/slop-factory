-- The Endless Dune-Cloud's world (#1017): every mesa has a thermal that rides past its top, and
-- the code-built island stays a small, anchored part budget with its sky.
local DuneWorld = require("../templates/simulator/src/server/DuneWorld")
local Enum = require("@lune/roblox").Enum

local function fakeRbx()
	local made = {}
	local cf = setmetatable({}, {
		__mul = function(a)
			return a
		end,
	})
	function cf.Inverse(self)
		return self
	end
	local function any()
		return cf
	end
	local rbx = {
		Instance = {
			new = function(class)
				local item = { ClassName = class, attrs = {}, tags = {} }
				function item.SetAttribute(self, k, value)
					self.attrs[k] = value
				end
				function item.AddTag(self, tag)
					table.insert(self.tags, tag)
				end
				table.insert(made, item)
				return item
			end,
		},
		Vector3 = { new = any },
		CFrame = { new = any, Angles = any, fromMatrix = any },
		Color3 = { fromRGB = any },
		ColorSequence = { new = any },
		NumberSequence = { new = any },
		NumberSequenceKeypoint = { new = any },
		NumberRange = { new = any },
		Vector2 = { new = any },
		Enum = { Material = {}, PartType = {}, ModelStreamingMode = {}, NormalId = {} },
	}
	return rbx, made
end

return function(t)
	t.test("each mesa has a thermal beside it that rises past its top", function()
		for i, m in DuneWorld.MESAS do
			local reach = false
			for _, th in DuneWorld.THERMALS do
				local gap = math.sqrt((th[1] - m[1]) ^ 2 + (th[2] - m[3]) ^ 2)
				reach = reach or (gap <= 30 and th[3] >= m[2] + 10)
			end
			t.expect(reach, `mesa {i} has no thermal that reaches it`)
			t.expect(math.abs(m[1]) < DuneWorld.SIZE / 2 and math.abs(m[3]) < DuneWorld.SIZE / 2)
		end
	end)
	t.test(
		"the island builds anchored, small, with spice-dust thermals and a hazy starry sky",
		function()
			local rbx, made = fakeRbx()
			local lighting = {}
			local world = DuneWorld.build(rbx, "workspace", lighting)
			local count, parts = {}, 0
			for _, item in made do
				count[item.Name or item.ClassName] = (count[item.Name or item.ClassName] or 0) + 1
				if item.ClassName == "Part" then
					parts += 1
					t.expect(item.Anchored == true, `{item.Name} anchored`)
				end
				if item.Name == "Thermal" then -- an invisible trigger in the Thermals folder
					t.expect(item.CanCollide == false and item.Transparency == 1 and item.attrs.Top)
					t.expect(item.CanQuery == false and item.Parent.Name == "Thermals")
				end
				if item.ClassName == "Beam" or item.Name == "SpiceDust" then
					t.expect(item.Parent.Name == "Thermal", `{item.Name} swirls in a thermal`)
				end
				if item.Name == "SpiceDust" then -- Lite and reduced motion reach it (#1569)
					t.expect(item.tags[1] == "WorldFx", "the dust stream tags WorldFx")
				end
			end
			t.expect(count.Thermal == #DuneWorld.THERMALS and count.Mesa == #DuneWorld.MESAS)
			t.expect(
				count.Moon == 2 and count.DustStorm == 8 and count.Eye == 2,
				"two moons, storms"
			)
			t.expect(parts < 200, `{parts} parts`)
			t.expect(world.island.Parent == "workspace" and world.npc.Parent.Name == "DesertChosen")
			t.expect(
				world.npc.Name == "ChosenRoot" and count.Robe == 1,
				"the fallback block figure"
			)
			local ridges = #DuneWorld.RIDGES * DuneWorld.RIDGE_SEGMENTS * 2
			t.expect(
				count.Ridge == ridges and count.Ledge == 2 * #DuneWorld.MESAS,
				"ridges, ledges"
			)
			t.expect(
				count.Sky == 1
					and count.Atmosphere == 1
					and lighting.ClockTime >= 17
					and lighting.ClockTime < 18.5,
				"golden hour"
			)
			t.expect(count.HeatTint == 1, "a warm heat-haze tint")
			local sights = count.WreckedKite == 1
				and count.Caravan == 1
				and count.Trunk == 3
				and count.Harvester == 1
			t.expect(sights and count.SandPlume == DuneWorld.TRAIL, "landmarks, the Wurm's trail")
			t.expect(count.SpiceDust == #DuneWorld.THERMALS, "a dust emitter in every column")
			t.expect(count.Ribbon == 6 * #DuneWorld.THERMALS, "three helix ribbons, two Beams each")
		end
	)
	t.test("no solid rock or dune buries the spawn or the Desert Chosen", function()
		local roblox = require("@lune/roblox")
		local game = roblox.Instance.new("DataModel")
		local world =
			DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"))
		local n = DuneWorld.NPC
		local keep = { { 0, 3, 0 }, { n[1], 3, n[3] } } -- the spawn pad and the NPC, standing height
		local chosen = world.npc.Parent
		for _, part in world.island:GetDescendants() do
			local solid = part:IsA("BasePart") and part.CanCollide
			if solid and not part:IsA("SpawnLocation") and not part:IsDescendantOf(chosen) then
				local at, r = part.CFrame.Position, part.Size.X / 2
				for _, spot in keep do
					local gap = math.sqrt(
						(at.X - spot[1]) ^ 2 + (at.Y - spot[2]) ^ 2 + (at.Z - spot[3]) ^ 2
					)
					-- A ball by its radius; anything else by its box (in its own axes), 3 studs out.
					local inside = part.CFrame:PointToObjectSpace(
						roblox.Vector3.new(spot[1], spot[2], spot[3])
					)
					local boxed = math.abs(inside.X) < part.Size.X / 2 + 3
						and math.abs(inside.Y) < part.Size.Y / 2 + 3
						and math.abs(inside.Z) < part.Size.Z / 2 + 3
					local covers = if part.Shape == Enum.PartType.Ball then gap <= r + 3 else boxed
					t.expect(not covers, `{part.Name} covers ({spot[1]}, {spot[3]})`)
				end
			end
		end
		local onSand = world.island.Dunes:GetChildren() -- every ridge and landmark on the sand
		for _, part in world.island.Landmarks:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(onSand, part)
			end
		end
		for _, part in onSand do
			local at, edge = part.CFrame.Position, DuneWorld.SIZE / 2 - 8
			t.expect(math.abs(at.X) < edge and math.abs(at.Z) < edge, `{part.Name} off the edge`)
		end
		-- A named tree: only Folders under the island, every part inside one.
		for _, child in world.island:GetChildren() do
			t.expect(child:IsA("Folder") or child:IsA("Model"), `{child.Name} is loose`)
		end
		for _, mesa in world.island.Mesas:GetChildren() do -- layered: ledges stepping in under it
			local top = mesa:FindFirstChild("MesaTop")
			for _, ledge in mesa:GetChildren() do
				t.expect(
					ledge.Name ~= "Ledge" or ledge.Size.Y < top.Size.Y,
					"a ledge under the top"
				)
			end
		end
		local columns = world.island.Thermals:GetChildren()
		t.expect(#columns == #DuneWorld.THERMALS)
		for _, column in columns do -- the real classes take every property the build sets
			t.expect(column:FindFirstChild("SpiceDust"):IsA("ParticleEmitter"))
			local ribbon = column:FindFirstChildOfClass("Beam")
			t.expect(ribbon.Attachment0.Parent == column and ribbon.CurveSize0 > 0)
		end
	end)
	t.test("Terrain sand runs past the haze, and no Terrain dune buries the spawn", function()
		local roblox = require("@lune/roblox")
		local fills = {}
		local terrain = setmetatable({}, {
			__index = function(_, kind)
				return function(_, ...)
					table.insert(fills, { kind = kind, args = { ... } })
				end
			end,
		})
		local game = roblox.Instance.new("DataModel")
		DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"), terrain)
		local low, high = 0, 0 -- the sand sheets: tops at y = 0, far past the playable square
		for i = 1, 4 do
			local cf, size = fills[i].args[1], fills[i].args[2]
			t.expect(fills[i].kind == "FillBlock" and fills[i].args[3] == Enum.Material.Sand)
			t.expect(cf.Position.Y + size.Y / 2 == 0, "the sand's top at y = 0")
			low = math.min(low, cf.Position.X - size.X / 2, cf.Position.Z - size.Z / 2)
			high = math.max(high, cf.Position.X + size.X / 2, cf.Position.Z + size.Z / 2)
		end
		t.expect(-low >= DuneWorld.SIZE * 0.75 and high >= DuneWorld.SIZE * 0.75, "to the haze")
		t.expect(DuneWorld.SIZE >= 2000, "a desert about 2,000 studs across")
		local n, L = DuneWorld.NPC, DuneWorld.LANDMARKS
		local keep = { { 0, 3, 0 }, { n[1], 3, n[3] } } -- the spawn, the NPC and the landmarks
		for _, spot in { L.kite, L.caravan, L.oasis, L.harvester } do
			table.insert(keep, { spot[1], 3, spot[2] })
		end
		local buttes, water, cut = 0, false, {}
		for _, f in fills do
			local a = f.args
			buttes += if f.kind == "FillCylinder"
					and a[4] == Enum.Material.Sandstone
					and a[2] >= 80
				then 1
				else 0
			local spring = f.kind == "FillCylinder" and a[4] == Enum.Material.Water
			water = water
				or spring and a[1].Position.X == L.oasis[1] and a[1].Position.Z == L.oasis[2]
			if f.kind == "FillBlock" and a[3] == Enum.Material.Air then
				table.insert(cut, a)
			end
		end
		t.expect(buttes >= 5 and water, "the mesa range's buttes and the oasis's water")
		local th = DuneWorld.THERMALS[14] -- the canyon's thermal and the caravan: in the channel
		for _, spot in { { th[1], th[2] }, L.caravan } do
			local open = false
			for _, a in cut do
				local inside = a[1]:PointToObjectSpace(roblox.Vector3.new(spot[1], 1, spot[2]))
				local floor = a[1].Position.Y - a[2].Y / 2
				open = open
					or (
						math.abs(inside.X) < a[2].X / 2 - 8
						and math.abs(inside.Z) < a[2].Z / 2
						and floor <= 0
					)
			end
			t.expect(open, `({spot[1]}, {spot[2]}) is not in the canyon channel`)
		end
		for _, f in fills do
			if f.kind == "FillBall" and f.args[3] ~= Enum.Material.Air then
				for _, spot in keep do
					local gap = (f.args[1] - roblox.Vector3.new(spot[1], spot[2], spot[3])).Magnitude
					t.expect(gap > f.args[2] + 3, `a Terrain dune covers ({spot[1]}, {spot[3]})`)
				end
			end
		end
	end)
	t.test(
		"the Wurm circles inside the breach pit's bowl, its rim rock clear of thermals",
		function()
			local WurmPath = require("../templates/simulator/src/shared/WurmPath")
			local p, pit = DuneWorld.REGIONS.breachPit, DuneWorld.PIT
			t.expect(
				WurmPath.CENTRE[1] == p[1] and WurmPath.CENTRE[2] == p[2],
				"it circles the pit"
			)
			local rim = math.sqrt(pit.radius ^ 2 - pit.up ^ 2)
			for s = 0, 180, 5 do
				local head = WurmPath.head(3, 1e9 + s)
				t.expect(
					math.sqrt((head.X - p[1]) ^ 2 + (head.Z - p[2]) ^ 2) < rim,
					"inside the rim"
				)
				t.expect(DuneWorld.floor(head.X, head.Z) < 0, "over the bowl")
			end
			t.expect(
				DuneWorld.floor(p[1], p[2]) == pit.up - pit.radius and DuneWorld.floor(0, 0) == 0
			)
			local roblox = require("@lune/roblox")
			local rocks = {}
			local terrain = setmetatable({}, {
				__index = function(_, kind)
					return function(_, at, r, m)
						if kind == "FillBall" and m == Enum.Material.Rock then
							table.insert(rocks, { at, r })
						end
					end
				end,
			})
			local game = roblox.Instance.new("DataModel")
			DuneWorld.build(
				roblox,
				game:GetService("Workspace"),
				game:GetService("Lighting"),
				terrain
			)
			t.expect(#rocks >= 8, "the rim's rock")
			for _, rock in rocks do
				for _, th in DuneWorld.THERMALS do
					local gap = math.sqrt((rock[1].X - th[1]) ^ 2 + (rock[1].Z - th[2]) ^ 2)
					t.expect(
						gap > rock[2] + DuneWorld.THERMAL_RADIUS,
						"a rim rock in a thermal's foot"
					)
				end
			end
		end
	)

	t.test(
		"the Terrain raycast seats the Chosen, with flat ground where physics is absent",
		function()
			local terrain = {}
			local paramsSeen = nil
			local rbx = {
				Vector3 = {
					new = function(x, y, z)
						return { X = x, Y = y, Z = z }
					end,
				},
				RaycastParams = {
					new = function()
						return {}
					end,
				},
				Enum = { RaycastFilterType = { Include = {} } },
			}
			local into = {}
			function into.Raycast(_, origin, direction, params)
				paramsSeen = params
				t.expect(origin.Y == 120 and direction.Y == -240, "a downward ray")
				return { Position = { Y = 2 } }
			end
			t.expect(DuneWorld.sandHeight(rbx, into, terrain, 14, 14) == 2, "the sand's height")
			t.expect(paramsSeen.FilterDescendantsInstances[1] == terrain, "terrain only")
			t.expect(DuneWorld.sandHeight(rbx, into, nil, 14, 14) == 0, "flat under Lune")
		end
	)

	t.test("the Blender DesertChosen clones onto the root, facing the spawn", function()
		local roblox = require("@lune/roblox")
		local game = roblox.Instance.new("DataModel")
		local source = roblox.Instance.new("Model")
		source.Name = "DesertChosen"
		local parts = {}
		for _, row in
			{
				{ "Head", 0, 6.514, -0.051, 2.366 },
				{ "Eyes", 0, 6.554, -1.45, 0.368 },
				{ "Staff", 1.89, 4.412, -0.35, 8.265 },
				{ "RightFoot", 0.56, 0.21, -0.14, 0.402 },
			}
		do
			local piece = roblox.Instance.new("MeshPart")
			piece.Name, piece.Anchored, piece.CanCollide = row[1], false, true
			piece.MeshId = "rbxassetid://123"
			piece.Size = roblox.Vector3.new(1, row[5], 1)
			piece.CFrame = roblox.CFrame.new(row[2], row[3], row[4])
			piece.Parent = source
			parts[row[1]] = piece
		end
		local rebuilds = 0
		local meshApi = {
			assets = {
				CreateMeshPartAsync = function()
					rebuilds += 1
					return roblox.Instance.new("MeshPart")
				end,
			},
			content = {
				fromUri = function(id)
					return id
				end,
			},
		}
		local world = DuneWorld.build(
			roblox,
			game:GetService("Workspace"),
			game:GetService("Lighting"),
			nil,
			source,
			meshApi
		)
		local holder = world.npc.Parent
		local rig = holder and holder:FindFirstChild("BlenderChosen")
		t.expect(rig ~= nil and rig ~= source, "the shipped model cloned")
		t.expect(rebuilds == 4, "every Rojo mesh rebuilt before placement")
		t.expect(holder:FindFirstChild("Robe") == nil, "no block figure beside the rig")
		t.expect(world.npc.Name == "ChosenRoot" and world.npc.CanCollide, "the prompt root")
		local head, eyes = rig:FindFirstChild("Head"), rig:FindFirstChild("Eyes")
		t.expect(head and eyes and rig:FindFirstChild("Staff"), "the rig's parts")
		for _, piece in rig:GetDescendants() do
			if piece:IsA("BasePart") then
				t.expect(piece.Anchored and not piece.CanCollide, `{piece.Name} static`)
			end
		end
		t.expect(parts.Head.Anchored == false and parts.Head.CanCollide, "the source is unchanged")
		t.expect(eyes.Transparency == 1 and not eyes:HasTag("Pulse"), "the Blender eyes hide")
		local glows = {}
		for _, piece in rig:GetDescendants() do
			if piece.Name == "EyeGlow" then
				table.insert(glows, piece)
			end
		end
		t.expect(#glows == 2, "two code-built eyes")
		for _, glow in glows do
			local offset = head.CFrame:ToObjectSpace(glow.CFrame).Position
			t.expect(
				glow.Parent == rig and glow.Material == roblox.Enum.Material.Neon,
				"neon in the rig"
			)
			t.expect(glow:HasTag("Pulse") and glow:GetAttribute("speed") == 1.3, "the slow pulse")
			t.expect(offset.Z < -1.1 and math.abs(offset.X) > 0.2, "proud of the head's face")
		end
		local foot = rig:FindFirstChild("RightFoot")
		local sole = foot.CFrame.Position.Y - foot.Size.Y / 2
		t.expect(math.abs(sole) < 0.01, "the bounding-box bottom stands on the ground")
		t.expect(
			math.abs(world.npc.CFrame.Position.Y - (3.35 - 0.009)) < 0.01,
			"the prompt root rides the same lift"
		)
		local function planar(pos)
			return math.sqrt(pos.X ^ 2 + pos.Z ^ 2)
		end
		t.expect(
			planar(eyes.CFrame.Position) < planar(head.CFrame.Position),
			"the eyes look toward the spawn"
		)
	end)
	t.test("the block DesertChosen remains the fallback without ChosenMeshes", function()
		local roblox = require("@lune/roblox")
		local game = roblox.Instance.new("DataModel")
		local world =
			DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"))
		local holder = world.npc.Parent
		t.expect(world.npc.Name == "ChosenRoot" and world.npc.Transparency == 1, "the prompt root")
		t.expect(holder:FindFirstChild("BlenderChosen") == nil, "no mesh without the source")
		t.expect(
			holder:FindFirstChild("Robe") ~= nil and #holder:GetChildren() >= 4,
			"block fallback"
		)
	end)
	t.test("thermal glide routes reach every region from the spawn's mesa range", function()
		local reached = {}
		for i = 1, 6 do -- the mesa range's columns: a walk from the spawn
			reached[i] = true
		end
		local grew = true
		while grew do -- hop on from any reached column whose top carries far enough
			grew = false
			for i, th in DuneWorld.THERMALS do
				for j, from in DuneWorld.THERMALS do
					local gap = math.sqrt((th[1] - from[1]) ^ 2 + (th[2] - from[2]) ^ 2)
					local reach = (from[3] + 12) * DuneWorld.HOP
					if reached[j] and not reached[i] and gap <= reach then
						reached[i], grew = true, true
					end
				end
			end
		end
		for name, at in DuneWorld.REGIONS do
			local near = false
			for i, th in DuneWorld.THERMALS do
				near = near
					or (reached[i] and math.sqrt((th[1] - at[1]) ^ 2 + (th[2] - at[2]) ^ 2) <= 150)
			end
			t.expect(near, `no thermal route reaches the {name}`)
			t.expect(math.abs(at[1]) < DuneWorld.SIZE / 2 and math.abs(at[2]) < DuneWorld.SIZE / 2)
		end
	end)
	t.test("the Horizon group streams in for good (#1569)", function()
		local roblox = require("@lune/roblox")
		local game = roblox.Instance.new("DataModel")
		local world =
			DuneWorld.build(roblox, game:GetService("Workspace"), game:GetService("Lighting"))
		local horizon = world.island.Horizon
		t.expect(
			horizon:IsA("Model")
				and horizon.ModelStreamingMode == Enum.ModelStreamingMode.Persistent,
			"the moons and dust storms stay in view from anywhere"
		)
	end)
end
