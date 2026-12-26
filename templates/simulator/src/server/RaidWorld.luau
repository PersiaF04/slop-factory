-- The Sovereign's Sky-Fortress (#981), code-built: the raid site, its energy-dome shields on
-- pads, the Iron Sovereign himself and the gust rings. `rbx` is Roblox (or Lune's roblox).
local RaidWorld = {}

RaidWorld.SITE = { x = 0, y = 260, z = 300, size = 160 } -- fallback platform, no fortress
RaidWorld.GUST = { every = 4, grow = 3, reach = 70, band = 4, height = 12, push = 90 }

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

-- `count` pads in a ring around the centre, each under a green or purple energy dome.
function RaidWorld.shields(rbx: any, parent: any, centre: any, count: number): { any }
	local v, at = rbx.Vector3.new, rbx.CFrame.new
	local root = rbx.Instance.new("Model")
	root.Name, root.Parent = "RaidShields", parent
	local radius, pads = math.max(30, count * 3), {}
	for i = 1, count do
		local a = 2 * math.pi * i / count
		local cf = centre * at(math.cos(a) * radius, 0, math.sin(a) * radius)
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
