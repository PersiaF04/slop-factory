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
			t.expect(parts < 100, `{parts} parts`)
			t.expect(world.island.Parent == "workspace" and world.npc.Name == "DesertChosen")
			t.expect(count.Sky == 1 and count.Atmosphere == 1 and lighting.ClockTime > 18)
			t.expect(count.HeatTint == 1, "a warm heat-haze tint")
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
		for _, part in world.island:GetChildren() do
			if part:IsA("BasePart") and part.CanCollide and part.Shape == Enum.PartType.Ball then
				local at, r = part.CFrame.Position, part.Size.X / 2
				for _, spot in keep do
					local gap = math.sqrt(
						(at.X - spot[1]) ^ 2 + (at.Y - spot[2]) ^ 2 + (at.Z - spot[3]) ^ 2
					)
					t.expect(gap > r + 3, `{part.Name} covers ({spot[1]}, {spot[3]})`)
				end
			end
		end
		local columns = world.island.Thermals:GetChildren()
		t.expect(#columns == #DuneWorld.THERMALS)
		for _, column in columns do -- the real classes take every property the build sets
			t.expect(column:FindFirstChild("SpiceDust"):IsA("ParticleEmitter"))
			local ribbon = column:FindFirstChildOfClass("Beam")
			t.expect(ribbon.Attachment0.Parent == column and ribbon.CurveSize0 > 0)
		end
		local belly = world.island:FindFirstChild("Belly")
		t.expect(belly.CFrame.Position.Y + belly.Size.Y / 2 <= -4, "the belly stays under the sand")
	end)
end
