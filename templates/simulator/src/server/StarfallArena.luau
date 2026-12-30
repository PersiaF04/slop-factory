--!strict
-- The Starfall Bowl in the world (#1807 cutover): clones the Blender arena (StarfallArena/Bowl,
-- every mesh non-colliding) to a spot in the sky, scales it SCALE times (#1756 upscale) and
-- gives it plain collision: the quilt floor, a ring of slope blocks up to the cushion wall, and
-- an invisible wall ring that keeps players in. Eight vent columns in two rings (named
-- StarfallVent, `Top` attribute) carry players up for the gold stars, and a CatchSpawn marker
-- stands on the moon gate's pad. Pure over `rbx` for specs.
local StarfallArena = {}

-- Linear scale over the Blender bowl (built at 1 stud = 1 m): 2x is 4x the floor's area.
-- Starfall.SCALE mirrors it (the shared rules can't require a server module; the spec checks).
StarfallArena.SCALE = 2
local K = StarfallArena.SCALE
StarfallArena.AT = { 0, 400, 2000 } -- the bowl floor's centre, clear sky east of the islands
StarfallArena.FLOOR = 43 * K -- studs: the floor disc's radius (Starfall.RADIUS is 40 * SCALE)
StarfallArena.SLOPE = { from = 42 * K, to = 48 * K, rise = 3 * K } -- grass up to the cushions
StarfallArena.WALL = { r = 50 * K, height = 16 * K } -- the invisible ring behind the cushions
StarfallArena.SEGMENTS = 24
-- Updrafts: the Blender four at 45 degrees (r 30 * K) and four more clones of them between,
-- halfway in. Top 48 (34 before): a glide falls 7 studs/s (StarfallLift.GLIDE) to the gold
-- star's 6 studs, so 6 s at a 16 studs/s run carries 96 studs, past the ~50 from any floor
-- point to its nearest vent. Drops start above it (StarfallRound.HIGH 56).
StarfallArena.VENTS = { r = 30 * K, inner = 15 * K, top = 48, radius = 4 * K }
StarfallArena.SPAWN = { 0, 1, -38 * K } -- on the floor just inside the moon gate, facing in
StarfallArena.FALLEN = -20 -- studs under the floor: a player this low is put back on the spawn

-- Whether a bowl-space position has fallen off the island (and needs putting back).
function StarfallArena.fell(p: { number }): boolean
	return p[2] < StarfallArena.FALLEN
end

-- The bowl-space position ({ x, y, z }, y up from the floor) of a world point.
function StarfallArena.local_(pivot: any, world: any): { number }
	local p = pivot:PointToObjectSpace(world)
	return { p.X, p.Y, p.Z }
end

function StarfallArena.build(rbx: any, template: any, parent: any): any
	local v, cf, ang = rbx.Vector3.new, rbx.CFrame.new, rbx.CFrame.Angles
	local at = cf(StarfallArena.AT[1], StarfallArena.AT[2], StarfallArena.AT[3])
	local bowl = template:Clone()
	bowl.Name = "StarfallBowl"
	-- Persistent: every client reads its vents and draws the drops against its pivot.
	bowl.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent
	-- The template's parts sit around the floor's centre at the origin; without this its pivot
	-- is its bounding box's centre and the meshes land 19 studs above their collision.
	bowl.WorldPivot = rbx.CFrame.new()
	bowl:PivotTo(at)
	bowl:ScaleTo(K) -- about the pivot: the floor's centre stays at AT
	local hit = rbx.Instance.new("Folder")
	hit.Name, hit.Parent = "Collision", bowl
	local function block(name: string, size: any, there: any, shape: any?): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at * there
		p.Transparency, p.CastShadow, p.CanQuery = 1, false, false
		if shape then
			p.Shape = shape
		end
		p.Parent = hit
		return p
	end
	block(
		"Floor",
		v(2, StarfallArena.FLOOR * 2, StarfallArena.FLOOR * 2),
		cf(0, -1, 0) * ang(0, 0, math.pi / 2),
		rbx.Enum.PartType.Cylinder
	)
	local s, w, n = StarfallArena.SLOPE, StarfallArena.WALL, StarfallArena.SEGMENTS
	local run, chord = s.to - s.from, 2 * math.pi * s.to / n + 1
	local tilt = math.atan2(s.rise, run)
	for i = 0, n - 1 do
		local a = i * 2 * math.pi / n
		local mid = (s.from + s.to) / 2
		local face = cf(math.sin(a) * mid, s.rise / 2 - 0.5, math.cos(a) * mid) * ang(0, a, 0)
		block(
			"Slope",
			v(chord, 1, math.sqrt(run * run + s.rise * s.rise) + 0.5),
			face * ang(-tilt, 0, 0)
		)
		block(
			"Wall",
			v(2 * math.pi * w.r / n + 1, w.height, 2),
			cf(math.sin(a) * w.r, s.rise + w.height / 2, math.cos(a) * w.r) * ang(0, a, 0)
		)
	end
	-- Visible dressing survives a plain or unresolved Blender mesh: scale bands, a
	-- broken cloud rim and glowing lift columns make the bowl read from spawn.
	local dress = rbx.Instance.new("Folder")
	dress.Name, dress.Parent = "Dressing", bowl
	local function visible(
		name: string,
		size: any,
		there: any,
		rgb: { number },
		transparency: number,
		shape: any?
	): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at * there
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = transparency, false, false, false
		if shape then
			p.Shape = shape
		end
		if rbx.Enum.Material then
			p.Material = rbx.Enum.Material.SmoothPlastic
		end
		p.Parent = dress
		return p
	end
	for band, radius in { 20, 40, 60, 80 } do
		-- Concentric solid discs make the rings: largest lowest, smallest highest, in two
		-- close sky tones. The old order put the largest disc on top and hid the rest.
		local rgb = if band % 2 == 0 then { 166, 205, 238 } else { 184, 218, 246 }
		visible(
			`ScaleBand{radius}`,
			v(0.08, radius * 2, radius * 2),
			cf(0, 0.12 + (4 - band) * 0.1, 0) * ang(0, 0, math.pi / 2),
			rgb,
			0.2,
			rbx.Enum.PartType.Cylinder
		)
	end
	for i = 0, 15 do
		local a = i * math.pi / 8
		local r = StarfallArena.WALL.r - 3 + (i % 3)
		visible(
			`RimCloud{i}`,
			v(8 + i % 4, 3 + i % 2, 6 + (i + 1) % 3),
			cf(math.sin(a) * r, 1.4 + (i % 3) * 0.7, math.cos(a) * r),
			if i % 2 == 0 then { 242, 231, 207 } else { 190, 220, 245 },
			0.12,
			rbx.Enum.PartType.Ball
		)
	end
	local sp0 = StarfallArena.SPAWN
	visible(
		"SpawnRing",
		v(0.2, 10, 10),
		cf(sp0[1], sp0[2] + 0.1, sp0[3]) * ang(0, 0, math.pi / 2),
		{ 216, 177, 60 },
		0.2,
		rbx.Enum.PartType.Cylinder
	)
	local vents = rbx.Instance.new("Folder")
	vents.Name, vents.Parent = "Vents", bowl
	local ve, mesh = StarfallArena.VENTS, bowl:FindFirstChild("Vent0")
	for k = 0, 7 do
		local a, r = k * math.pi / 4, if k % 2 == 1 then ve.r else ve.inner
		local x, z = math.cos(a) * r, -math.sin(a) * r
		if k % 2 == 0 and mesh then -- the inner ring: clones of the (scaled) Blender vent
			local copy = mesh:Clone()
			copy.Name, copy.CFrame, copy.Parent = `Vent{4 + k // 2}`, at * cf(x, 0.75 * K, z), bowl
		end
		local col = block(
			"StarfallVent",
			v(ve.top, ve.radius * 2, ve.radius * 2),
			cf(x, ve.top / 2, z) * ang(0, 0, math.pi / 2),
			rbx.Enum.PartType.Cylinder
		)
		col.CanCollide, col.CanTouch, col.Parent = false, false, vents
		col:SetAttribute("Top", ve.top)
		local glow = visible(
			`VentGlow{k}`,
			v(ve.top * 0.72, ve.radius * 1.6, ve.radius * 1.6),
			cf(x, ve.top * 0.36, z) * ang(0, 0, math.pi / 2),
			{ 255, 214, 90 },
			0.58,
			rbx.Enum.PartType.Cylinder
		)
		if rbx.Enum.Material then
			glow.Material = rbx.Enum.Material.Neon
		end
	end
	local sp = StarfallArena.SPAWN
	local spawn = block("CatchSpawn", v(6, 1, 6), cf(sp[1], sp[2] - 0.5, sp[3]))
	spawn.CanCollide = false -- a marker on the floor; the floor disc holds the player
	bowl.Parent = parent
	return bowl
end

return table.freeze(StarfallArena)
