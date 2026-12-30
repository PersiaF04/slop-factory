-- The Sovereign's Sky-Fortress (#981), code-built: the raid site, its energy-dome shields on
-- pads, the Iron Sovereign himself and the gust rings. `rbx` is Roblox (or Lune's roblox).
local RaidWorld = {}

-- #1756: the raid deck is the fortress's 110-stud deck grown SCALE times (Patchwork grows the
-- keep by it): 198 studs, 3.2x the floor. The fallback platform is that same deck, so the deck
-- watch (SITE.size) matches either; wider would hit the hub's lookout tower (x 108, top y 259).
RaidWorld.SCALE = 1.8
RaidWorld.SITE = { x = 0, y = 260, z = 300, size = 198 } -- fallback platform, no fortress
-- Rings reach the grown deck's edge (70 -> 126) as fast as before (grow 3 -> 5 a step); the
-- push rises by sqrt(SCALE) (90 -> 120): an edge gust still throws you about as far, for its size.
RaidWorld.GUST = { every = 4, grow = 5, reach = 126, band = 4, height = 12, push = 120 }

local function part(rbx: any, parent: any, name: string, size: any, cf: any, rgb: { number })
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
	p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	p.Material = rbx.Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- The raid's centre (a CFrame on the deck): the tagged fortress when another lane built it,
-- else a metal platform at SITE.
function RaidWorld.site(rbx: any, parent: any, fortress: any?): any
	if fortress then
		return fortress:GetPivot()
	end
	local s, v = RaidWorld.SITE, rbx.Vector3.new
	local cf, metal = rbx.CFrame.new(s.x, s.y, s.z), { 120, 125, 135 }
	local deck = part(rbx, parent, "RaidDeck", v(s.size, 4, s.size), cf, metal)
	deck.Material = rbx.Enum.Material.DiamondPlate
	return rbx.CFrame.new(s.x, s.y + 2, s.z)
end

-- Shield rings stay on the grown 198-stud deck: the outer ring's pads end inside its walls
-- (93.6 out), a pad needs `gap` studs of arc, and each further ring sits `step` studs in, down
-- to `inner` (the 36-stud clearing round the Sovereign, grown). Up to three rings now.
RaidWorld.RING = { least = 54, outer = 80, step = 20, gap = 25, inner = 36, per = 6 }

-- The rings for `count` shields, outermost first: { radius, n }. One ring at `per` studs a
-- shield (`least` at least) while it fits; past that the outer ring fills and the rest move in.
function RaidWorld.rings(count: number): { { radius: number, n: number } }
	local ring, rings, left = RaidWorld.RING, {}, count
	local radius = math.clamp(count * ring.per, ring.least, ring.outer)
	while left > 0 do
		local last = radius - ring.step < ring.inner -- the innermost ring takes what is left
		local n = if last then left else math.min(left, math.floor(2 * math.pi * radius / ring.gap))
		table.insert(rings, { radius = radius, n = n })
		left, radius = left - n, radius - ring.step
	end
	return rings
end

-- `count` pads in rings around the centre, each under a green or purple energy dome.
function RaidWorld.shields(rbx: any, parent: any, centre: any, count: number): { any }
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "RaidShields", parent
	local spots, pads = {}, {}
	for _, ring in RaidWorld.rings(count) do
		for k = 1, ring.n do
			local a = 2 * math.pi * k / ring.n
			table.insert(spots, { math.cos(a) * ring.radius, math.sin(a) * ring.radius })
		end
	end
	for i, spot in spots do
		local cf = centre * at(spot[1], 0, spot[2])
		local pad = part(rbx, root, `ShieldPad{i}`, v(12, 1, 12), cf, { 70, 70, 80 })
		local rgb = if i % 2 == 0 then { 170, 80, 255 } else { 60, 230, 120 }
		local dome = part(rbx, pad, "Dome", v(10, 10, 10), cf, rgb)
		dome.Shape, dome.Material = rbx.Enum.PartType.Ball, rbx.Enum.Material.ForceField
		dome.CanCollide, dome.Transparency = false, 0.3
		table.insert(pads, pad)
	end
	return pads
end

-- The Iron Sovereign: an original tin-pot tyrant in foil armour, a dented saucepan helmet
-- (the dent is a sunken dimple) and a tiny purple cape.
function RaidWorld.sovereign(rbx: any, parent: any, centre: any): any
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local model = rbx.Instance.new("Model")
	model.Name, model.Parent = "IronSovereign", parent
	local foil, steel = { 205, 210, 220 }, { 150, 150, 160 }
	local body = part(rbx, model, "Body", v(8, 9, 5), centre * at(0, 12, 0), foil)
	body.Material = rbx.Enum.Material.Foil
	for side = -1, 1, 2 do
		part(rbx, model, "Leg", v(3, 7, 3), centre * at(side * 2, 3.5, 0), foil).Material =
			rbx.Enum.Material.Foil
		part(rbx, model, "Arm", v(2.5, 8, 2.5), centre * at(side * 5.5, 12, 0), foil).Material =
			rbx.Enum.Material.Foil
	end
	part(rbx, model, "Head", v(5, 5, 5), centre * at(0, 19, 0), { 250, 205, 170 })
	local pan = part(rbx, model, "Saucepan", v(3, 6.5, 6.5), centre * at(0, 22.5, 0), steel)
	pan.Shape, pan.Material = rbx.Enum.PartType.Cylinder, rbx.Enum.Material.Metal
	pan.CFrame = centre * at(0, 22.5, 0) * rbx.CFrame.Angles(0, 0, math.pi / 2)
	part(rbx, model, "Handle", v(1, 1, 6), centre * at(0, 22.5, -6), steel)
	local dent =
		part(rbx, model, "Dent", v(1.6, 1.6, 1.6), centre * at(1.8, 24, 1.4), { 95, 95, 105 })
	dent.Shape = rbx.Enum.PartType.Ball
	part(rbx, model, "Cape", v(4, 4, 0.3), centre * at(0, 13, 2.8), { 120, 40, 170 })
	model.PrimaryPart = body
	return model
end

-- Grows every part in `model` `k` times about `pivot`, like Model:ScaleTo (which Lune lacks).
function RaidWorld.grow(model: any, pivot: any, k: number)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(p.CFrame)
			p.Size, p.CFrame = p.Size * k, pivot * (rel - rel.Position + rel.Position * k)
		end
	end
end

-- One cartoon gust ring, flat on the deck; the wiring grows it each step and pushes players.
function RaidWorld.gust(rbx: any, parent: any, centre: any): any
	local ring =
		part(rbx, parent, "GustRing", rbx.Vector3.new(0.4, 2, 2), centre, { 200, 240, 255 })
	ring.Shape, ring.Material = rbx.Enum.PartType.Cylinder, rbx.Enum.Material.Neon
	ring.CFrame = centre * rbx.CFrame.Angles(0, 0, math.pi / 2)
	ring.CanCollide, ring.CanTouch, ring.Transparency = false, false, 0.6
	return ring
end

-- The push for a player at `pos` from a ring `radius` studs out: outward along the deck when
-- they stand on its edge, else nil. Never lethal; falling is handled by `nearest`.
function RaidWorld.push(rbx: any, centre: any, radius: number, pos: any): any?
	local g, d = RaidWorld.GUST, pos - centre
	local flat = (d.X * d.X + d.Z * d.Z) ^ 0.5
	if flat < 1 or math.abs(flat - radius) > g.band or math.abs(d.Y) > g.height then
		return nil
	end
	return rbx.Vector3.new(d.X / flat, 0.4, d.Z / flat) * g.push
end

-- The island spot closest to `pos`, where anyone who falls off the fortress lands again.
function RaidWorld.nearest(spots: { any }, pos: any): any
	local best, bestD = spots[1], math.huge
	for _, spot in spots do
		local d = (spot - pos).Magnitude
		if d < bestD then
			best, bestD = spot, d
		end
	end
	return best
end

return RaidWorld
