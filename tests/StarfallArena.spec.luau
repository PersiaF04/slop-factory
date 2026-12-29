-- The Starfall Bowl in the world (#1807 cutover): a cloned arena with floor, slope and wall
-- collision, four vent columns that don't collide, and the spawn pad on the rim.
local A = require("../templates/simulator/src/server/StarfallArena")

local function fakeRbx()
	local cf = {}
	cf.__index = cf
	local function new(x, y, z)
		return setmetatable({ p = { x or 0, y or 0, z or 0 } }, cf)
	end
	cf.__mul = function(a, b)
		return new(a.p[1] + b.p[1], a.p[2] + b.p[2], a.p[3] + b.p[3])
	end
	local made = {}
	local rbx = {
		Vector3 = {
			new = function(x, y, z)
				return { X = x, Y = y, Z = z }
			end,
		},
		CFrame = {
			new = new,
			Angles = function()
				return new()
			end,
		},
		Enum = {
			PartType = { Cylinder = "Cylinder" },
			ModelStreamingMode = { Persistent = "Persistent" },
		},
		Instance = {
			new = function(class)
				local i = { ClassName = class, attrs = {} }
				function i:SetAttribute(k, val)
					self.attrs[k] = val
				end
				table.insert(made, i)
				return i
			end,
		},
	}
	return rbx, made
end

return function(t)
	t.test("the bowl clones to its spot with collision, vents and a spawn", function()
		local rbx, made = fakeRbx()
		local pivot
		local template = {
			Clone = function()
				return {
					PivotTo = function(self, at)
						-- the floor's centre is the pivot before the move, not the bounding box's
						assert(self.WorldPivot and self.WorldPivot.p[2] == 0, "pivot first")
						pivot = at
					end,
				}
			end,
		}
		local parent = {}
		local bowl = A.build(rbx, template, parent)
		t.expect(bowl.Parent == parent and bowl.Name == "StarfallBowl", "parented and named")
		t.expect(
			pivot.p[1] == A.AT[1] and pivot.p[2] == A.AT[2] and pivot.p[3] == A.AT[3],
			"pivoted to AT"
		)
		local count = {}
		for _, i in made do
			if i.ClassName == "Part" then
				count[i.Name] = (count[i.Name] or 0) + 1
				t.expect(i.Anchored and i.Transparency == 1, `{i.Name} invisible, anchored`)
			end
		end
		t.expect(
			count.Floor == 1 and count.Slope == A.SEGMENTS and count.Wall == A.SEGMENTS,
			"collision"
		)
		t.expect(count.StarfallVent == 4 and count.CatchSpawn == 1, "vents and spawn")
		for _, i in made do
			if i.Name == "StarfallVent" then
				t.expect(
					i.CanCollide == false and i.attrs.Top == A.VENTS.top,
					"vents lift, never block"
				)
			end
		end
		t.expect(
			A.FLOOR >= 40 and A.WALL.r > A.SLOPE.to,
			"the floor holds every drop; the wall is behind the slope"
		)
		local s = A.SPAWN
		t.expect(
			math.sqrt(s[1] ^ 2 + s[3] ^ 2) < A.FLOOR,
			"the spawn stands on the floor, inside the wall"
		)
		t.expect(A.fell({ 0, A.FALLEN - 1, 0 }) and not A.fell({ 0, 0, 0 }), "a fall is caught")
	end)
end
