-- Critter Defence arena (#1611 redesign): the plateau from DefenceLayout — the cobble
-- trail channel, ground, quilted pads, stitched footprints, Seam and Anchor — the join
-- pad's prompt (shipped disabled for the view to enable) and the parked drone pool.
local roblox = require("@lune/roblox")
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

-- The floors players stand on; every other arena part is set dressing or a pooled drone.
local WALK = { Ground = true, Channel = true, DefencePad = true, Ramp = true, Hill = true }
WALK.HillTop = true
for i = 1, #L.PADS do
	WALK[`BuildPad{i}`] = true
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
		-- Structural: ground strips follow the path's grid lines — 23 on the Meadow board
		-- (#1893's 11 main legs plus the branch; the kerb pass is gone, so ground only).
		t.expect(#plan.ground <= 30, "part budget: " .. #plan.ground)
	end)
	t.test("stitched footprints walk each route at half opacity, off the centreline", function()
		local root = roblox.Instance.new("Model")
		DefenceWorld.build(roblox, root)
		local arena = root:FindFirstChild("DefenceArena") :: any
		local n, h = 0, L.PATH_WIDTH / 2
		for _, p in arena:GetDescendants() do
			if p.Name == "Footprint" then
				n += 1
				local at = p.CFrame.Position
				t.expect(
					p.Transparency == 0.5 and not p.CanCollide and not p.CanTouch,
					"a decor print"
				)
				t.expect(
					math.abs(at.Y - (s.y - DefenceWorld.SINK + 0.06)) < 1e-4,
					"on the trail floor"
				)
				local g = gap(at.X - s.x, at.Z - s.z)
				t.expect(g < h + 2, `a print on the path at {at.X - s.x},{at.Z - s.z}: {g}`)
			end
		end
		t.expect(n > 30 and n <= 160, `footprints: {n}`)
	end)
	t.test("twelve raised build pads stand at PADS with their PadId, and the hill", function()
		local root = roblox.Instance.new("Model")
		local built = DefenceWorld.build(roblox, root)
		local arena = root:FindFirstChild("DefenceArena") :: any
		for _, p in L.PADS do
			local pad = built.pads[p.id]
			local at, size = pad.CFrame.Position, pad.Size
			t.expect(pad:GetAttribute("PadId") == p.id and pad.CanCollide, `pad {p.id}`)
			t.expect(size == v(L.PAD_SIZE, DefenceWorld.PAD_RISE, L.PAD_SIZE), `pad {p.id} size`)
			t.expect(at.X == s.x + p.x and at.Z == s.z + p.z, `pad {p.id} at PADS`)
			t.expect(math.abs(at.Y + size.Y / 2 - s.y - DefenceWorld.PAD_RISE) < 1e-4, "raised")
			t.expect(pad.Material == roblox.Enum.Material.Fabric, `pad {p.id} is cloth`)
			t.expect(
				arena:FindFirstChild(`PadRim{p.id}`) ~= nil
					and arena:FindFirstChild(`PadQuilt{p.id}`) ~= nil,
				`pad {p.id} has its bevel rim and quilt square`
			)
		end
		local hill = (root:FindFirstChild("DefenceArena") :: any):FindFirstChild("Hill")
		t.expect(hill.CFrame.Position.X == s.x + L.HILL.x and hill.CanCollide, "the hill")
	end)
	t.test("build stands the arena, ends, a disabled DefenceJoin prompt and the pool", function()
		local root = roblox.Instance.new("Model")
		local built = DefenceWorld.build(roblox, root)
		local arena = root:FindFirstChild("DefenceArena") :: any
		t.expect(arena ~= nil and arena:FindFirstChild("KiteAnchor") ~= nil, "anchor stands")
		t.expect(arena:FindFirstChild("TornSeam") ~= nil, "the Seam stands")
		t.expect(built.mouth == DefenceWorld.point(roblox, "main", 0), "drones leave the Seam")
		local counts, floors = {}, {}
		for _, p in arena:GetDescendants() do
			if p:IsA("BasePart") then
				t.expect(p.Anchored, `{p.Name} anchored`)
				counts[p.Name] = (counts[p.Name] or 0) + 1
				local decor = not p.CanCollide and not p.CanQuery and not p.CanTouch
				t.expect(if WALK[p.Name] then p.CanCollide else decor, `{p.Name} collision`)
				if p.Name == "Ground" or p.Name == "Channel" then
					floors[p.Name] = p.CFrame.Position.Y + p.Size.Y / 2
				end
			end
		end
		local plan = DefenceWorld.floor()
		t.expect(counts.Ground == #plan.ground and counts.Kerb == nil, "the floor plan")
		t.expect(floors.Ground == s.y, "build ground on SITE")
		t.expect(math.abs(floors.Ground - floors.Channel - DefenceWorld.SINK) < 1e-4, "sunk")
		local prompt = built.pad:FindFirstChild("DefenceJoin") :: any
		t.expect(prompt ~= nil and prompt.Enabled == false, "prompt ships disabled")
		local pool = arena:FindFirstChild("DefencePool") :: any
		t.expect(#pool:GetChildren() == DefenceWorld.POOL, "pool parked")
		local body = pool:FindFirstChild("DefenceDrone1") :: any
		t.expect(body.CFrame.Position.Y < s.y, "drones parked under the plateau")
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
		t.expect(s.z + (L.SIZE.z + 6) / 2 <= -100, "clear of the ground: " .. s.z)
		local root = roblox.Instance.new("Model")
		local built = DefenceWorld.build(roblox, root, moved)
		t.expect(built.pad.CFrame.Position.Y > 100, "the pad sits on the moved plateau")
		t.expect(
			(root:FindFirstChild("DefenceArena") :: any):FindFirstChild("Ramp") == nil,
			"no ramp"
		)
		restore()
	end)
end
