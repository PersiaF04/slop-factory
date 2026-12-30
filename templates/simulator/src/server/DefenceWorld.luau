--!strict
-- The Critter Defence arena (#1611 redesign), code-built from DefenceLayout: a floating
-- plateau whose build ground stands SINK over the channel every route walks, the central
-- hill, twelve quilted build pads (a PadId attribute each), the Torn Seam where the
-- routes start, the Kite Anchor where they end, a join pad carrying a DefenceJoin
-- prompt and a parked pool of drone bodies the run reuses. The channel is a worn cobble
-- trail — soft grass edges, no road lines — with small stitched footprints showing the
-- way the drones walk (#1893's look pass). Plateau-local (x, z) is
-- SITE + local in the world. `rbx` is Roblox (or Lune's roblox); every part is anchored,
-- and set dressing never collides, queries or touches.
local DefenceLayout = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceLayout)
	else require("../shared/DefenceLayout")

local DefenceWorld = {}
local L = DefenceLayout

-- The plateau's centre on its build ground, past the plaza's east edge.
DefenceWorld.SITE = { x = 160, y = 24, z = 0 }
DefenceWorld.SINK = 0.6 -- the channel floor sits this far under the build ground
DefenceWorld.PAD_RISE = 0.5 -- a build pad stands this far over the build ground
DefenceWorld.JOIN = { x = -80, z = -66 } -- the join pad, plateau-local: north of the Seam
DefenceWorld.POOL = 40 -- parked drone bodies; a wave never holds more alive at once
DefenceWorld.PARK_Y = -15 -- studs under the island where returned bodies wait
DefenceWorld.TRAIL_STEP = 18 -- studs between the stitched footprints (12 was the old plateau's spacing)

-- A drone body's colour by type, read on every spawn; towers get a species hue.
DefenceWorld.BODIES = {
	scout = { 140, 160, 175 },
	runner = { 175, 130, 90 },
	plated = { 90, 95, 110 },
	glider = { 150, 175, 210 },
	mite = { 120, 90, 140 },
	aegis = { 70, 80, 95 },
	medic = { 140, 200, 150 },
	walker = { 60, 50, 70 },
}
DefenceWorld.HUES = {
	gale_moth = { 150, 200, 255 },
	thunder_ray = { 255, 220, 90 },
	puff_sprite = { 200, 160, 255 },
	leaf_glider = { 140, 220, 140 },
}

-- The plateau's volume (with the arch and the spool) centred over a candidate site.
function DefenceWorld.box(rbx: any, x: number, y: number, z: number): (any, any)
	return rbx.Vector3.new(x, y + 6, z), rbx.Vector3.new(L.SIZE.x + 6, 16, L.SIZE.z + 6)
end

-- Moves SITE off the map before build: a site inside a game's own ground (Kite Rush's hub
-- floor is at y 100, so the default sat in its rock and dropped everyone through the pad)
-- searches outward, `step` studs a ring, level with `level` (the spawn's floor), for the
-- nearest volume `blocked` reports empty. Returns whether the site moved (no ramp then).
function DefenceWorld.place(rbx: any, blocked: (any, any) -> boolean, level: number): boolean
	local s, step = DefenceWorld.SITE, 30
	if not blocked(DefenceWorld.box(rbx, s.x, s.y, s.z)) then
		return false
	end
	for ring = 0, 30 do
		for _, dir in { { 0, 0 }, { 0, -1 }, { 1, 0 }, { -1, 0 }, { 0, 1 } } do
			local x, z = s.x + dir[1] * ring * step, s.z + dir[2] * ring * step
			if
				(ring > 0 or dir[1] == 0 and dir[2] == 0)
				and not blocked(DefenceWorld.box(rbx, x, level, z))
			then
				s.x, s.y, s.z = x, level, z
				return true
			end
		end
	end
	return false -- nowhere clear: keep the default
end

-- Plateau-local (x, z) to the world, `y` studs over the build ground.
function DefenceWorld.world(rbx: any, x: number, z: number, y: number?): any
	local s = DefenceWorld.SITE
	return rbx.Vector3.new(s.x + x, s.y + (y or 0), s.z + z)
end

-- The channel floor `d` studs along a route (DefenceRun's drone distance).
function DefenceWorld.point(rbx: any, route: string, d: number): any
	local x, z = L.at(route, d)
	return DefenceWorld.world(rbx, x, z, -DefenceWorld.SINK)
end

-- The plateau split along every channel edge: sorted cell edges on x and z, and whether
-- a cell's centre lies in the channel (a segment's box, PATH_WIDTH wide, squared ends).
local function grid(): ({ number }, { number }, (x: number, z: number) -> boolean)
	local h, rects = L.PATH_WIDTH / 2, {}
	local xs, zs = { -L.SIZE.x / 2, L.SIZE.x / 2 }, { -L.SIZE.z / 2, L.SIZE.z / 2 }
	for _, r in { L.ROUTES.main, L.ROUTES.branch } do
		for i = 2, #r do
			local a, b = r[i - 1], r[i]
			local q = {
				math.min(a.x, b.x) - h,
				math.max(a.x, b.x) + h,
				math.min(a.z, b.z) - h,
				math.max(a.z, b.z) + h,
			}
			table.insert(rects, q)
			table.move({ q[1], q[2] }, 1, 2, #xs + 1, xs)
			table.move({ q[3], q[4] }, 1, 2, #zs + 1, zs)
		end
	end
	for _, list in { xs, zs } do
		table.sort(list)
		for i = #list, 2, -1 do
			if list[i] == list[i - 1] then
				table.remove(list, i)
			end
		end
	end
	local function sunk(x: number, z: number): boolean
		for _, q in rects do
			if x > q[1] and x < q[2] and z > q[3] and z < q[4] then
				return true
			end
		end
		return false
	end
	return xs, zs, sunk
end

export type Rect = { x: number, z: number, w: number, d: number } -- centre and size

-- The plateau's floor plan, plateau-local: `ground` boxes cover every cell off the
-- channel (cells merged into runs along x). The trail is what's left — its soft grass
-- edge needs no kerb line (#1893).
function DefenceWorld.floor(): { ground: { Rect } }
	local xs, zs, sunk = grid()
	local ground = {}
	local function cell(i: number, j: number): boolean
		return xs[i] ~= nil
			and xs[i + 1] ~= nil
			and zs[j] ~= nil
			and zs[j + 1] ~= nil
			and sunk((xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2)
	end
	local function add(list: { Rect }, x0: number, x1: number, z0: number, z1: number)
		table.insert(list, { x = (x0 + x1) / 2, z = (z0 + z1) / 2, w = x1 - x0, d = z1 - z0 })
	end
	for j = 1, #zs - 1 do
		local z0, z1, i = zs[j], zs[j + 1], 1
		while i < #xs do
			local k = i
			while xs[k + 1] and not cell(k, j) do
				k += 1
			end
			if k == i then
				i += 1
				continue
			end
			add(ground, xs[i], xs[k], z0, z1)
			i = k
		end
	end
	return { ground = ground }
end

local function part(rbx: any, parent: any, name: string, size: any, cf: any, rgb: { number })
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
	p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	p.Material = rbx.Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- Set dressing: seen, never stood on, hit or queried.
local function decor(p: any): any
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	return p
end

-- The whole arena under one persistent model: the trail slab, the build ground, the
-- hill, the quilted build pads, the footprints, the Seam and the Anchor, ramp, join pad
-- and pool.
function DefenceWorld.build(rbx: any, parent: any, moved: boolean?)
	local s, v, at = DefenceWorld.SITE, rbx.Vector3.new, rbx.CFrame.new
	local arena = rbx.Instance.new("Model")
	arena.Name, arena.Parent = "DefenceArena", parent
	arena.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	-- A box centred at plateau-local (x, z), `y` over the build ground.
	local function slab(name: string, x: number, y: number, z: number, size: any, rgb: { number })
		return part(rbx, arena, name, size, at(DefenceWorld.world(rbx, x, z, y)), rgb)
	end

	local sink, flat = DefenceWorld.SINK, rbx.CFrame.Angles(0, 0, math.rad(90))
	-- A worn cobble trail under the grass — the channel reads dirt-and-stones, not road.
	local channel = slab("Channel", 0, -sink - 1, 0, v(L.SIZE.x, 2, L.SIZE.z), { 150, 132, 104 })
	channel.Material = rbx.Enum.Material.Cobblestone
	local plan = DefenceWorld.floor()
	for _, g in plan.ground do
		slab("Ground", g.x, -sink / 2, g.z, v(g.w, sink, g.d), { 96, 172, 84 }).Material =
			rbx.Enum.Material.Grass
	end
	local h, lift, pads = L.HILL, DefenceWorld.PAD_RISE, {}
	for i, tier in { { 2, 4, 2 * h.radius }, { 5.5, 3, 1.2 * h.radius } } do
		local hill = slab(
			if i == 1 then "Hill" else "HillTop",
			h.x,
			tier[1],
			h.z,
			v(tier[2], tier[3], tier[3]),
			{ 110, 150, 80 }
		)
		hill.Shape, hill.CFrame = rbx.Enum.PartType.Cylinder, hill.CFrame * flat
	end
	-- Build spots: a low quilted pad — a kraft bevel rim under a fabric tile and a lighter
	-- stitched square inset — so a spot reads "place here", not a yellow floor tile.
	for _, p in L.PADS do
		decor(
			slab(
				`PadRim{p.id}`,
				p.x,
				0.12,
				p.z,
				v(L.PAD_SIZE + 1.2, 0.24, L.PAD_SIZE + 1.2),
				{ 140, 100, 68 }
			)
		)
		local pad = slab(
			`BuildPad{p.id}`,
			p.x,
			lift / 2,
			p.z,
			v(L.PAD_SIZE, lift, L.PAD_SIZE),
			{ 216, 168, 112 }
		)
		pad.Material = rbx.Enum.Material.Fabric
		pad:SetAttribute("PadId", p.id)
		pads[p.id] = pad
		decor(
			slab(
				`PadQuilt{p.id}`,
				p.x,
				lift + 0.04,
				p.z,
				v(L.PAD_SIZE - 1.4, 0.08, L.PAD_SIZE - 1.4),
				{ 238, 204, 150 }
			)
		).Material =
			rbx.Enum.Material.Fabric
	end
	-- Small stitched footprints down each route at half opacity — a dash alternating off
	-- the centreline, the way a walker's feet fall; the dressing's chevrons are gone.
	for _, route in { "main", "branch" } do
		local n = 0
		for d = 8, L.length(route) - 6, DefenceWorld.TRAIL_STEP do
			local x, z, hx, hz = L.at(route, d)
			if route == "branch" and L.gap("main", x, z) <= 1 then
				continue -- the main trail's prints already mark the shared leg
			end
			n += 1
			local side = if n % 2 == 0 then 1 else -1
			local mark = decor(
				slab(
					"Footprint",
					x - hz * 1.2 * side,
					-sink + 0.06,
					z + hx * 1.2 * side,
					v(0.7, 0.06, 1.5),
					{ 255, 245, 230 }
				)
			)
			mark.Transparency = 0.5
			mark.CFrame = mark.CFrame * rbx.CFrame.Angles(0, math.atan2(-hz, hx), 0)
		end
	end
	local m, a = L.ROUTES.main[1], L.ROUTES.main[#L.ROUTES.main]
	local arch = slab("TornSeam", m.x - 3, 6, m.z, v(2, 12, L.PATH_WIDTH + 2), { 40, 36, 48 })
	decor(arch).Material = rbx.Enum.Material.Slate
	local spool = decor(slab("KiteAnchor", a.x, 3, a.z, v(10, 6, 6), { 255, 212, 59 }))
	spool.Shape, spool.CFrame = rbx.Enum.PartType.Cylinder, spool.CFrame * flat
	-- The ramp up from the plaza's east edge and the join pad beside it.
	local run, rise = s.x - L.SIZE.x / 2 - 30, s.y
	local ramp = part(
		rbx,
		arena,
		"Ramp",
		v(math.sqrt(run * run + rise * rise) + 2, 1, 8),
		at(30 + run / 2, rise / 2, s.z) * rbx.CFrame.Angles(0, 0, math.atan(rise / run)),
		{ 96, 172, 84 }
	)
	if moved then -- a moved island floats beside the map; Play → Go reaches its pad
		ramp:Destroy()
	end
	local join = DefenceWorld.JOIN
	local pad = slab("DefencePad", join.x, 0.5, join.z, v(10, 1, 10), { 77, 171, 247 })
	pad.Material = rbx.Enum.Material.Glacier
	local prompt = rbx.Instance.new("ProximityPrompt")
	prompt.Name, prompt.Enabled, prompt.Parent = "DefenceJoin", false, pad -- the view enables it (#1104 style)
	-- Parked drone bodies; the run takes one per spawn, returns it on kill or leak.
	local pool = rbx.Instance.new("Model")
	pool.Name, pool.Parent = "DefencePool", arena
	local park = at(s.x, s.y + DefenceWorld.PARK_Y, s.z)
	for i = 1, DefenceWorld.POOL do
		local body = part(rbx, pool, `DefenceDrone{i}`, v(3, 3, 3), park, { 80, 80, 90 })
		decor(body).Shape = rbx.Enum.PartType.Ball
	end
	local mouth, anchor = DefenceWorld.point(rbx, "main", 0), DefenceWorld.point(rbx, "main", 1e9)
	return {
		arena = arena,
		pad = pad,
		pads = pads,
		mouth = mouth,
		anchor = anchor,
		pool = pool,
		park = park,
	}
end

return DefenceWorld
