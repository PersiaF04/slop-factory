--!strict
-- Landmarks (#1168): where an island's windmills and kite-shop stalls stand. Each piece goes on
-- open grass in the island's outer band, clear of the scenery already standing there, of the
-- other pieces and of the headings bridges take, so the hub reads as a scattered village and
-- every other island gets a windmill to spot it by. Pure and seeded; specced with Lune.
-- IslandDress hands it the island's discs and their reach (it requires this module).

local Landmarks = {}

Landmarks.HUB = { "Windmill", "Stall", "Windmill", "Stall", "Windmill", "Stall" }
Landmarks.ISLAND = { "Windmill" }
Landmarks.CLEAR = { Windmill = 16, Stall = 14 } -- studs of open grass round each kind
Landmarks.APART = 60 -- studs between any two pieces
Landmarks.BAND = { 0.55, 0.85 } -- how far out, as a share of the rim's reach
Landmarks.TRIES = 60 -- candidate spots per piece before it is left out
Landmarks.BIG = 150 -- studs: wider than this is ground (discs, rings), not standing scenery
Landmarks.LANE = 12 -- degrees kept open either side of a bridge's heading (its walk inland)

export type Disc = { x: number, z: number, top: number, radius: number } -- IslandDress.Disc
export type Box = { x: number, z: number, ex: number, ez: number } -- centre and half extents
export type Piece = { kind: string, x: number, y: number, z: number, angle: number }

-- The standing scenery on an island as flat boxes: every part whose top rises above the grass,
-- from 3 studs across (tufts and flowers don't count) up to BIG.
function Landmarks.blocked(island: any, top: number): { Box }
	local boxes = {}
	for _, part in island:GetDescendants() do
		if part:IsA("BasePart") then
			local cf, half = part.CFrame, part.Size / 2
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local function extent(axis: string): number
				return math.abs(r[axis]) * half.X
					+ math.abs(u[axis]) * half.Y
					+ math.abs(l[axis]) * half.Z
			end
			local ex, ey, ez = extent("X"), extent("Y"), extent("Z")
			local wide = math.max(ex, ez) * 2
			if cf.Position.Y + ey > top + 0.05 and wide >= 3 and wide < Landmarks.BIG then
				table.insert(boxes, { x = cf.Position.X, z = cf.Position.Z, ex = ex, ez = ez })
			end
		end
	end
	return boxes
end

-- The pieces for one island, `kinds` in order; a piece with no free spot is left out. `reach`
-- is how far the grass reaches along an angle (IslandDress.reach).
function Landmarks.plan(
	discs: { Disc },
	reach: ({ Disc }, number) -> number,
	blocked: { Box },
	others: { { x: number, z: number } },
	random: () -> number,
	kinds: { string }
): { Piece }
	local c, top = discs[1], -math.huge
	for _, d in discs do
		top = math.max(top, d.top)
	end
	local pieces: { Piece } = {}
	local function free(kind: string, x: number, z: number, angle: number): boolean
		for _, o in others do
			local off = math.atan2(o.z - c.z, o.x - c.x) - angle
			if math.abs((off + math.pi) % (2 * math.pi) - math.pi) <= math.rad(Landmarks.LANE) then
				return false
			end
		end
		local clear = Landmarks.CLEAR[kind]
		for _, b in blocked do
			if math.abs(x - b.x) < b.ex + clear and math.abs(z - b.z) < b.ez + clear then
				return false
			end
		end
		for _, p in pieces do
			if (p.x - x) ^ 2 + (p.z - z) ^ 2 < Landmarks.APART ^ 2 then
				return false
			end
		end
		return true
	end
	for _, kind in kinds do
		for _ = 1, Landmarks.TRIES do
			local angle = random() * 2 * math.pi
			local share = Landmarks.BAND[1] + (Landmarks.BAND[2] - Landmarks.BAND[1]) * random()
			local r = reach(discs, angle) * share
			local x, z = c.x + math.cos(angle) * r, c.z + math.sin(angle) * r
			if free(kind, x, z, angle) then
				table.insert(pieces, { kind = kind, x = x, y = top, z = z, angle = angle })
				break
			end
		end
	end
	return pieces
end

-- Sail cloth per island, cycled: each island's windmill is told apart by its colour.
Landmarks.SAILS = { { 250, 246, 236 }, { 255, 196, 72 }, { 96, 186, 255 }, { 255, 120, 150 } }
Landmarks.WOOD, Landmarks.WHITE = { 150, 104, 66 }, { 244, 238, 226 }
Landmarks.AWNING = { 232, 76, 76 } -- stall stripes alternate this with white
Landmarks.KITES = { { 255, 210, 60 }, { 90, 200, 120 }, { 120, 140, 255 } }
Landmarks.PENNANTS = 5 -- per bunting string, two strings a stall

-- Builds the pieces into `into` (an island's Dress) as Landmarks/<Kind>_<n>. Windmill sails are
-- two crossed bars tagged Spin, in step by one `phase`; stall kites Sway. No collision but the
-- tower and counter, so players can't walk through them. Bunting pennants Sway too (#1217).
function Landmarks.build(pieces: { Piece }, rbx: any, into: any, sails: { number }): any
	local v, cf, M = rbx.Vector3.new, rbx.CFrame, rbx.Enum.Material
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "Landmarks", into
	local function part(m: any, name: string, size: any, at: any, rgb: { number }, solid: boolean?)
		local p = rbx.Instance.new(if name == "Pennant" then "WedgePart" else "Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
		p.CanCollide, p.CanTouch, p.CanQuery = solid == true, false, solid == true
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	-- A curved string of pennants from `a` to `b` (local points), sagging `sag` in the middle.
	local function bunting(m: any, base: any, a: any, b: any, sag: number)
		for k = 1, Landmarks.PENNANTS do
			local u = k / (Landmarks.PENNANTS + 1)
			local at = a:Lerp(b, u) - v(0, sag * (1 - (2 * u - 1) ^ 2), 0)
			local rgb = if k % 2 == 0 then Landmarks.WHITE else Landmarks.AWNING
			local pennant = part(
				m,
				"Pennant",
				v(0.2, 1.6, 1.2),
				base * cf.new(at) * cf.Angles(math.pi, math.pi / 2, 0),
				rgb
			)
			-- Sway rocks it about its Z, which runs along the string: it swings in the breeze.
			pennant:SetAttribute("amplitude", 12)
			pennant:SetAttribute("speed", 2.2)
			pennant:AddTag("Sway")
		end
	end
	for i, piece in pieces do
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = `{piece.kind}_{i}`, root
		-- LookVector points out from the island's centre.
		local base = cf.new(piece.x, piece.y, piece.z) * cf.Angles(0, -piece.angle - math.pi / 2, 0)
		if piece.kind == "Windmill" then
			part(m, "Tower", v(10, 18, 10), base * cf.new(0, 9, 0), Landmarks.WHITE, true).Material =
				M.WoodPlanks
			part(m, "Tower", v(8, 14, 8), base * cf.new(0, 25, 0), Landmarks.WHITE, true).Material =
				M.WoodPlanks
			local cap = base * cf.new(0, 33, 0) * cf.Angles(0, math.pi / 2, 0)
			part(m, "Cap", v(10, 9, 9), cap, Landmarks.AWNING).Shape = rbx.Enum.PartType.Cylinder
			local axle = base * cf.new(0, 31, -7) * cf.Angles(math.pi / 2, 0, 0) -- Y along the axle
			local phase = (piece.x * 7 + piece.z * 3) % 90
			for bar = 0, 1 do
				local at = axle * cf.Angles(0, bar * math.pi / 2, 0)
				local sail = part(m, "Sail", v(34, 0.6, 4.5), at, sails)
				sail.Material = M.Fabric
				sail:SetAttribute("phase", phase) -- the second bar's rest is already turned 90
				sail:SetAttribute("speed", 40)
				sail:AddTag("Spin")
			end
		else -- a kite-shop stall; its front (the counter) faces the island's centre
			local front = base * cf.Angles(0, math.pi, 0)
			part(m, "Counter", v(12, 3.5, 4), front * cf.new(0, 1.75, 0), Landmarks.WOOD, true).Material =
				M.WoodPlanks
			for _, post in
				{ { -5.6, 2.5, 9 }, { 5.6, 2.5, 9 }, { -5.6, -2.5, 7 }, { 5.6, -2.5, 7 } }
			do
				local at = front * cf.new(post[1], post[3] / 2, post[2])
				part(m, "Post", v(0.8, post[3], 0.8), at, Landmarks.WOOD).Material = M.Wood
			end
			for k = 0, 3 do
				local rgb = if k % 2 == 0 then Landmarks.AWNING else Landmarks.WHITE
				local at = front * cf.new(-4.5 + k * 3, 8.2, 0) * cf.Angles(math.rad(-14), 0, 0)
				part(m, "Awning", v(3, 0.4, 7.2), at, rgb).Material = M.Fabric
			end
			for k, rgb in Landmarks.KITES do
				local at = front * cf.new(-7 + k * 3.5, 4.6, -3.4) * cf.Angles(0, 0, math.pi / 4)
				local kite = part(m, "Kite", v(2.2, 2.2, 0.2), at, rgb)
				kite:SetAttribute("amplitude", 10)
				kite:AddTag("Sway")
			end
			local pole = front * cf.new(-16, 5, -4)
			part(m, "Pole", v(0.6, 10, 0.6), pole, Landmarks.WOOD).Material = M.Wood
			bunting(m, front, v(-5.6, 7.2, -3.7), v(5.6, 7.2, -3.7), 0.8) -- under the awning's lip
			bunting(m, front, v(-16, 9.6, -4), v(-5.6, 7.2, -3.7), 1.6) -- out to the pole
		end
	end
	return root
end

return Landmarks
