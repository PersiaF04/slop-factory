-- Critter Defence arena (#1611 Part 3): the island, the 60-stud seam ends, the join pad's
-- prompt (shipped disabled for the view to enable) and the parked drone pool.
local roblox = require("@lune/roblox")
local DefenceRun = require("../templates/simulator/src/server/DefenceRun")
local DefenceWorld = require("../templates/simulator/src/server/DefenceWorld")
local L = require("../templates/simulator/src/shared/DefenceLayout")

local v = roblox.Vector3.new
local s = DefenceWorld.SITE

-- Studs from (x, z) to the nearest route's centreline.
local function gap(x: number, z: number): number
	return math.min(L.gap("main", x, z), L.gap("branch", x, z))
end

local function inside(r: any, x: number, z: number): boolean
	return math.abs(x - r.x) < r.w / 2 and math.abs(z - r.z) < r.d / 2
end

return function(t)
	t.test("board points map plateau-local studs onto SITE, the channel floor SINK down", function()
		t.expect(DefenceWorld.world(roblox, 3, -4, 2) == v(s.x + 3, s.y + 2, s.z - 4), "offset")
		local m, a = L.ROUTES.main[1], L.ROUTES.main[#L.ROUTES.main]
		local y = s.y - DefenceWorld.SINK
		t.expect(DefenceWorld.point(roblox, "main", 0) == v(s.x + m.x, y, s.z + m.z), "Seam")
		t.expect(DefenceWorld.point(roblox, "branch", 1e9) == v(s.x + a.x, y, s.z + a.z), "Anchor")
	end)
	t.test("the floor plan grounds everything off the channel, once, and never the path", function()
		local plan, h = DefenceWorld.floor(), L.PATH_WIDTH / 2
		for x = -L.SIZE.x / 2 + 0.25, L.SIZE.x / 2, 1 do
			for z = -L.SIZE.z / 2 + 0.25, L.SIZE.z / 2, 1 do
				local n = 0
				for _, r in plan.ground do
					n += if inside(r, x, z) then 1 else 0
				end
				local g = gap(x, z)
				t.expect(n <= 1, `ground overlaps at {x},{z}`)
				t.expect(g >= h or n == 0, `ground on the path at {x},{z}`)
				t.expect(g <= h * math.sqrt(2) or n == 1, `a hole in the ground at {x},{z}`)
			end
		end
		t.expect(#plan.ground + #plan.kerbs <= 100, "part budget: " .. #plan.ground + #plan.kerbs)
	end)
	t.test("kerbs line the channel's edge on the ground side", function()
		local plan, h = DefenceWorld.floor(), L.PATH_WIDTH / 2
		t.expect(#plan.kerbs > 0, "kerbs laid")
		for _, k in plan.kerbs do
			t.expect(math.abs(math.min(k.w, k.d) - 0.6) < 1e-6, "a thin strip")
			local onGround = false
			for _, r in plan.ground do
				onGround = onGround or inside(r, k.x, k.z)
			end
			local g = gap(k.x, k.z)
			t.expect(onGround and g >= h and g <= h + 0.6 + 1e-6, `kerb at {k.x},{k.z}: {g}`)
		end
	end)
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
