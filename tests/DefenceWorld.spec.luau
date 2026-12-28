-- Critter Defence arena (#1611 Part 3): the island, the 60-stud seam ends, the join pad's
-- prompt (shipped disabled for the view to enable) and the parked drone pool.
local roblox = require("@lune/roblox")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")
local DefenceWorld = require("../templates/simulator/src/server/DefenceWorld")

local v = roblox.Vector3.new
local s = DefenceWorld.SITE

return function(t)
	t.test("the lane runs PATH studs from the mouth to the anchor across the island", function()
		t.expect(
			DefenceWorld.lane(roblox, 0) == v(s.x - DefenceRun.PATH / 2, s.y, s.z),
			"mouth end"
		)
		t.expect(
			DefenceWorld.lane(roblox, DefenceRun.PATH) == v(s.x + DefenceRun.PATH / 2, s.y, s.z),
			"anchor end"
		)
		t.expect(DefenceWorld.lane(roblox, DefenceRun.PATH / 2) == v(s.x, s.y, s.z), "midpoint")
	end)
	t.test("tower spots stand off the seam on alternating shoulders", function()
		local a, b = DefenceWorld.spot(roblox, 4), DefenceWorld.spot(roblox, 12)
		t.expect(a.Z - s.z == 7 and b.Z - s.z == -7, "shoulders alternate")
	end)
	t.test("build stands the arena, ends, a disabled DefenceJoin prompt and the pool", function()
		local root = roblox.Instance.new("Model")
		local built = DefenceWorld.build(roblox, root)
		local arena = root:FindFirstChild("DefenceArena") :: any
		t.expect(arena ~= nil and arena:FindFirstChild("KiteAnchor") ~= nil, "anchor stands")
		t.expect(
			arena:FindFirstChild("TornSeam") ~= nil and arena:FindFirstChild("Seam") ~= nil,
			"seam ends"
		)
		local prompt = built.pad:FindFirstChild("DefenceJoin") :: any
		t.expect(prompt ~= nil and prompt.Enabled == false, "prompt ships disabled")
		local pool = arena:FindFirstChild("DefencePool") :: any
		t.expect(#pool:GetChildren() == DefenceWorld.POOL, "pool parked")
		local body = pool:FindFirstChild("DefenceDrone1") :: any
		t.expect(body.Anchored and body.CFrame.Position.Y < s.y, "drones parked under the island")
	end)
	t.test("place keeps a clear default and moves a buried one to the nearest open spot", function()
		local home = { x = s.x, y = s.y, z = s.z }
		local function restore()
			s.x, s.y, s.z = home.x, home.y, home.z
		end
		t.expect(not DefenceWorld.place(roblox, function()
			return false
		end, 100) and s.y == home.y, "a clear default stays put")
		-- Kite Rush: ground fills z > -100 up to y 100; open sky south of it.
		local moved = DefenceWorld.place(roblox, function(centre, size)
			return centre.Z + size.Z / 2 > -100
		end, 100)
		t.expect(moved and s.y == 100 and s.x == home.x, "level with the spawn, same x")
		t.expect(s.z + (s.size + 6) / 2 <= -100, "clear of the ground: " .. s.z)
		local root = roblox.Instance.new("Model")
		local built = DefenceWorld.build(roblox, root, moved)
		t.expect(built.pad.CFrame.Position.Y > 100, "the pad sits on the moved island")
		t.expect(
			(root:FindFirstChild("DefenceArena") :: any):FindFirstChild("Ramp") == nil,
			"no ramp"
		)
		restore()
	end)
end
