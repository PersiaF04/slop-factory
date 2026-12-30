-- The Starfall Bowl in the world (#1807 cutover): a cloned arena with floor, slope and wall
-- collision, eight vent columns that don't collide, and the spawn pad on the rim; scaled up
-- SCALE times (#1756), with every drop and floor point inside a vent's glide.
local A = require("../templates/simulator/src/server/StarfallArena")
local Starfall = require("../templates/simulator/src/shared/Starfall")
local fs = require("@lune/fs")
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
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
		Enum = {
			PartType = { Cylinder = "Cylinder", Ball = "Ball" },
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
		local collision =
			{ Floor = true, Slope = true, Wall = true, StarfallVent = true, CatchSpawn = true }
		for _, i in made do
			if i.ClassName == "Part" then
				count[i.Name] = (count[i.Name] or 0) + 1
				if collision[i.Name] then
					t.expect(i.Anchored and i.Transparency == 1, `{i.Name} invisible, anchored`)
				end
			end
		end
		t.expect(
			count.Floor == 1 and count.Slope == A.SEGMENTS and count.Wall == A.SEGMENTS,
			"collision"
		)
		t.expect(scaled == A.SCALE and A.SCALE >= 1.75, "the meshes scale up (>= 3x the area)")
		t.expect(count.StarfallVent == 8 and count.CatchSpawn == 1, "vents and spawn")
		local bands, clouds, glows = 0, 0, 0
		local bandY, bandColor = {}, {}
		for _, i in made do
			local radius = tonumber(string.match(i.Name or "", "^ScaleBand(%d+)$"))
			if radius then
				bands += 1
				bandY[radius], bandColor[radius] = i.CFrame.p[2], i.Color
				t.expect(i.Transparency < 1 and not i.CanCollide, "a visible non-blocking band")
			elseif string.match(i.Name or "", "^RimCloud") then
				clouds += 1
			elseif string.match(i.Name or "", "^VentGlow") then
				glows += 1
				t.expect(i.Transparency < 1 and not i.CanCollide, "a visible lift column")
			end
		end
		t.expect(bands == 4 and clouds == 16 and glows == 8, "the bowl is dressed")
		t.expect(
			bandY[20] > bandY[40] and bandY[40] > bandY[60] and bandY[60] > bandY[80],
			"smaller floor rings sit above the larger discs they complete"
		)
		local inner, outer = bandColor[20], bandColor[80]
		t.expect(
			math.abs(inner[1] - outer[1]) <= 20
				and math.abs(inner[2] - outer[2]) <= 20
				and math.abs(inner[3] - outer[3]) <= 20,
			"the floor rings use two close tones"
		)
		t.expect(count.SpawnRing == 1 and count.SpawnStar == nil, "the spawn ring has no head ball")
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
		t.expect(s[3] == Starfall.ENTRY_Z, "the guided lane starts from the real spawn")
		t.expect(A.fell({ 0, A.FALLEN - 1, 0 }) and not A.fell({ 0, 0, 0 }), "a fall is caught")
	end)

	t.test("the production caller supplies the dressing's Color3 dependency", function()
		local source = fs.readFile("templates/simulator/src/server/init.server.luau")
		local at = string.find(source, "local starfall =", 1, true)
		local stop = string.find(source, "local pivot, clock", at or 1, true)
		t.expect(at ~= nil and stop ~= nil, "the Starfall startup block is found")
		local block = string.sub(source, at :: number, (stop :: number) - 1)
		t.expect(
			string.find(block, "Color3 = Color3", 1, true) ~= nil,
			"the arena caller passes Color3"
		)
	end)
end
