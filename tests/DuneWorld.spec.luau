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
				local item = { ClassName = class, attrs = {} }
				function item.SetAttribute(self, k, value)
					self.attrs[k] = value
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
			end
			t.expect(count.Thermal == #DuneWorld.THERMALS and count.Mesa == #DuneWorld.MESAS)
			t.expect(
				count.Moon == 2 and count.DustStorm == 8 and count.Eye == 2,
				"two moons, storms"
			)
			t.expect(parts < 200, `{parts} parts`)
			t.expect(world.island.Parent == "workspace" and world.npc.Parent.Name == "DesertChosen")
			local ridges = #DuneWorld.RIDGES * DuneWorld.RIDGE_SEGMENTS * 2
			t.expect(
				count.Ridge == ridges and count.Ledge == 2 * #DuneWorld.MESAS,
				"ridges, ledges"
			)
			t.expect(count.Sky == 1 and count.Atmosphere == 1 and lighting.ClockTime > 18)
			t.expect(count.HeatTint == 1, "a warm heat-haze tint")
			local sights = count.WreckedKite == 1 and count.Caravan == 1 and count.Pool == 1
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
		local n = DuneWorld.NPC
		for _, f in fills do
			if f.kind == "FillBall" and f.args[3] ~= Enum.Material.Air then
				for _, spot in { { 0, 3, 0 }, { n[1], 3, n[3] } } do
					local gap = (f.args[1] - roblox.Vector3.new(spot[1], spot[2], spot[3])).Magnitude
					t.expect(gap > f.args[2] + 3, `a Terrain dune covers ({spot[1]}, {spot[3]})`)
				end
			end
		end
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
end
