-- The Starfall Bowl in the world (#1807 cutover): a cloned arena with floor, slope and wall
-- collision, eight vent columns that don't collide, and the spawn pad on the rim; scaled up
-- SCALE times (#1756), with every drop and floor point inside a vent's glide.
local A = require("../templates/simulator/src/server/StarfallArena")
local Starfall = require("../templates/simulator/src/shared/Starfall")
local Lift = require("../templates/simulator/src/client/StarfallLift")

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
		local pivot, scaled
		local copies = {}
		local vent = {
			Clone = function()
				local c = {}
				table.insert(copies, c)
				return c
			end,
		}
		local template = {
			Clone = function()
				return {
					PivotTo = function(self, at)
						-- the floor's centre is the pivot before the move, not the bounding box's
						assert(self.WorldPivot and self.WorldPivot.p[2] == 0, "pivot first")
						pivot = at
					end,
					ScaleTo = function(_, k)
						assert(pivot, "scaled about the floor's centre, after the move")
						scaled = k
					end,
					FindFirstChild = function(_, name)
						return if name == "Vent0" then vent else nil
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
		t.expect(scaled == A.SCALE and A.SCALE >= 1.75, "the meshes scale up (>= 3x the area)")
		t.expect(count.StarfallVent == 8 and count.CatchSpawn == 1, "vents and spawn")
		t.expect(#copies == 4 and copies[1].Parent == bowl, "the inner ring clones the vent mesh")
		for _, i in made do
			if i.Name == "StarfallVent" then
				t.expect(
					i.CanCollide == false and i.attrs.Top == A.VENTS.top,
					"vents lift, never block"
				)
			end
		end
		t.expect(Starfall.SCALE == A.SCALE, "the drops scale with the bowl")
		t.expect(
			A.FLOOR >= Starfall.RADIUS + 3 and A.WALL.r > A.SLOPE.to,
			"the floor holds every drop; the wall is behind the slope"
		)
		-- a glide from a vent's top falls at GLIDE to the gold star's height at a 16 studs/s run
		local glide = (A.VENTS.top - Starfall.GLIDE) / -Lift.GLIDE * 16
		local vents = {}
		for _, i in made do
			if i.Name == "StarfallVent" then
				table.insert(vents, i.CFrame.p)
			end
		end
		for x = -Starfall.RADIUS, Starfall.RADIUS, 4 do
			for z = -Starfall.RADIUS, Starfall.RADIUS, 4 do
				local near = math.huge
				for _, p in vents do
					near = math.min(
						near,
						math.sqrt((p[1] - A.AT[1] - x) ^ 2 + (p[3] - A.AT[3] - z) ^ 2)
					)
				end
				t.expect(x * x + z * z > Starfall.RADIUS ^ 2 or near <= glide, `gold at {x},{z}`)
			end
		end
		local s = A.SPAWN
		t.expect(
			math.sqrt(s[1] ^ 2 + s[3] ^ 2) < A.FLOOR,
			"the spawn stands on the floor, inside the wall"
		)
		t.expect(A.fell({ 0, A.FALLEN - 1, 0 }) and not A.fell({ 0, 0, 0 }), "a fall is caught")
	end)
end
