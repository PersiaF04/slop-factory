-- The Endless Dune-Cloud's world (#1017): every mesa has a thermal that rides past its top, and
-- the code-built island stays a small, anchored part budget with its sky.
local DuneWorld = require("../templates/simulator/src/server/DuneWorld")

local function fakeRbx()
	local made = {}
	local cf = setmetatable({}, {
		__mul = function(a)
			return a
		end,
	})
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
		CFrame = { new = any, Angles = any },
		Color3 = { fromRGB = any },
		Enum = { Material = {}, PartType = {}, ModelStreamingMode = {} },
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
		"the island builds anchored, small, with see-through thermals and a starry sky",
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
				if item.Name == "Thermal" then
					t.expect(
						item.CanCollide == false and item.Transparency > 0.5 and item.attrs.Top
					)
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
		end
	)
end
