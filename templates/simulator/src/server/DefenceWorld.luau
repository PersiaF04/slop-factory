--!strict
-- The Critter Defence arena (#1611 Part 3), code-built like RaidWorld: a floating island
-- east of the plaza with a 60-stud seam lane from the Torn Seam mouth to the Kite Anchor,
-- a join pad carrying a DefenceJoin prompt, and a parked pool of drone bodies the run
-- reuses. `rbx` is Roblox (or Lune's roblox); everything here is anchored parts.
local DefenceRun = require("./DefenceRun") -- PATH is the run's; the world maps it
local DefenceLayout = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceLayout)
	else require("../shared/DefenceLayout")

local DefenceWorld = {}
local L = DefenceLayout

-- A floating island past the plaza's east edge, low enough to read the hub from.
DefenceWorld.SITE = { x = 110, y = 24, z = 0, size = 84 }
DefenceWorld.SINK = 0.6 -- the redesign's channel floor sits this far under the build ground
DefenceWorld.POOL = 40 -- parked drone bodies; a wave never holds more alive at once
DefenceWorld.PARK_Y = -15 -- studs under the island where returned bodies wait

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

-- The island's volume (its rim, the arch and the spool) centred over a candidate site.
function DefenceWorld.box(rbx: any, x: number, y: number, z: number): (any, any)
	local w = DefenceWorld.SITE.size + 6
	return rbx.Vector3.new(x, y + 6, z), rbx.Vector3.new(w, 16, w)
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

local function ends(rbx: any)
	local s, v = DefenceWorld.SITE, rbx.Vector3.new
	return v(s.x - DefenceRun.PATH / 2, s.y, s.z), v(s.x + DefenceRun.PATH / 2, s.y, s.z)
end

-- The point `d` studs along the seam (0 at the mouth, PATH at the anchor).
function DefenceWorld.lane(rbx: any, d: number): any
	local mouth, anchor = ends(rbx)
	return mouth + (anchor - mouth) * (d / DefenceRun.PATH)
end

-- Where a tower stands beside the seam at `d` (alternating shoulders, 7 studs off-lane).
function DefenceWorld.spot(rbx: any, d: number): any
	return DefenceWorld.lane(rbx, d)
		+ rbx.Vector3.new(0, 0, if math.floor(d / 8) % 2 == 0 then 7 else -7)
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

-- The plateau's floor plan, plateau-local: `ground` boxes cover every cell off the channel
-- (cells merged into runs along x), and a 0.6-stud `kerbs` strip lines every ground edge
-- that meets the channel. The channel is what's left.
function DefenceWorld.floor(): { ground: { Rect }, kerbs: { Rect } }
	local xs, zs, sunk = grid()
	local ground, kerbs = {}, {}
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
				if cell(k, j - 1) then
					add(kerbs, xs[k], xs[k + 1], z0, z0 + 0.6)
				end
				if cell(k, j + 1) then
					add(kerbs, xs[k], xs[k + 1], z1 - 0.6, z1)
				end
				k += 1
			end
			if k == i then
				i += 1
				continue
			end
			add(ground, xs[i], xs[k], z0, z1)
			if cell(i - 1, j) then
				add(kerbs, xs[i], xs[i] + 0.6, z0, z1)
			end
			if cell(k, j) then
				add(kerbs, xs[k] - 0.6, xs[k], z0, z1)
			end
			i = k
		end
	end
	return { ground = ground, kerbs = kerbs }
end

local function part(rbx: any, parent: any, name: string, size: any, cf: any, rgb: { number })
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
	p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	p.Material = rbx.Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- The whole arena under one persistent model: island, ramp, seam, ends, pad, pool.
function DefenceWorld.build(rbx: any, parent: any, moved: boolean?)
	local s, v, at = DefenceWorld.SITE, rbx.Vector3.new, rbx.CFrame.new
	local arena = rbx.Instance.new("Model")
	arena.Name, arena.Parent = "DefenceArena", parent
	arena.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent

	local mouth, anchor = ends(rbx)
	local flat = rbx.CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's round axis is X
	local floor = part(
		rbx,
		arena,
		"Floor",
		v(2, s.size, s.size),
		at(s.x, s.y - 1, s.z) * flat,
		{ 96, 172, 84 }
	)
	floor.Shape = rbx.Enum.PartType.Cylinder
	local rim = part(
		rbx,
		arena,
		"Rim",
		v(1, s.size + 6, s.size + 6),
		at(s.x, s.y - 1.6, s.z) * flat,
		{ 72, 148, 66 }
	)
	rim.Shape = rbx.Enum.PartType.Cylinder
	-- The seam strip the drones march down, mouth arch to anchor spool.
	local seam = part(
		rbx,
		arena,
		"Seam",
		v(DefenceRun.PATH, 0.4, 6),
		at(s.x, s.y + 0.2, s.z),
		{ 122, 106, 96 }
	)
	seam.Material = rbx.Enum.Material.Slate
	local arch =
		part(rbx, arena, "TornSeam", v(10, 12, 2), at(mouth.X, s.y + 5, mouth.Z), { 40, 36, 48 })
	arch.Material = rbx.Enum.Material.Slate
	local spool = part(
		rbx,
		arena,
		"KiteAnchor",
		v(10, 6, 6),
		at(anchor.X, s.y + 4, anchor.Z) * flat,
		{ 255, 212, 59 }
	)
	spool.Shape = rbx.Enum.PartType.Cylinder
	-- The ramp up from the plaza's east edge and the join pad beside it.
	local run, rise = s.x - s.size / 2 - 30, s.y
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
	local pad = part(
		rbx,
		arena,
		"DefencePad",
		v(10, 1, 10),
		at(s.x - s.size / 2 + 8, s.y + 0.5, s.z + 12),
		{ 77, 171, 247 }
	)
	pad.Material = rbx.Enum.Material.Glacier
	local prompt = rbx.Instance.new("ProximityPrompt")
	prompt.Name, prompt.Enabled, prompt.Parent = "DefenceJoin", false, pad -- the view enables it (#1104 style)
	-- Parked drone bodies; the run takes one per spawn, returns it on kill or leak.
	local pool = rbx.Instance.new("Model")
	pool.Name, pool.Parent = "DefencePool", arena
	local park = at(s.x, s.y + DefenceWorld.PARK_Y, s.z)
	for i = 1, DefenceWorld.POOL do
		local body = part(rbx, pool, `DefenceDrone{i}`, v(3, 3, 3), park, { 80, 80, 90 })
		body.Shape = rbx.Enum.PartType.Ball
	end
	return { arena = arena, pad = pad, mouth = mouth, anchor = anchor, pool = pool, park = park }
end

return DefenceWorld
