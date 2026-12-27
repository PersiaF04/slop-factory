--!strict
-- Island dressing (#1168): layered, irregular rock cliffs under a hand-built island's grass rim
-- and waterfalls spilling off its edges, so the floating islands read as rock with depth rather
-- than flat discs. `plan` is pure and seeded (Lune specs); the dressing goes inside the island's
-- own model, so the Patchwork Sky tilts it with the island and its undo puts it back.
local IslandDress = {}

-- Each cliff band: studs in from the rim, studs below the grass top, and its slab height. The
-- bands step in and down, so the underside tapers like a rock spur.
IslandDress.TIERS = {
	{ inset = 2, drop = 1.5, height = 18, depth = 10 },
	{ inset = 16, drop = 14, height = 26, depth = 14 },
	{ inset = 38, drop = 34, height = 34, depth = 18 },
}
IslandDress.SAMPLES = 24 -- slabs per band round an island; the hub (it has the spawns) gets more
IslandDress.HUB_SAMPLES = 36
IslandDress.FALLS = 2 -- waterfalls per island
-- `out`: studs past the rim, clear of the top band's slabs (they reach ~4 out, leaning).
IslandDress.FALL = { width = 14, height = 70, stream = 24, out = 7 }
IslandDress.CLEAR = 35 -- degrees: no waterfall this near the heading of another island's bridge
IslandDress.ROCK = { { 132, 116, 100 }, { 108, 96, 88 }, { 86, 78, 74 } } -- per band, top lightest
IslandDress.WATER = { 132, 206, 250 }

export type Disc = { x: number, z: number, top: number, radius: number }
export type Slab = {
	tier: number,
	angle: number,
	x: number,
	y: number,
	z: number,
	width: number,
	height: number,
	lean: number,
}
export type Fall = { angle: number, x: number, z: number, top: number }
export type Plan = { cliffs: { Slab }, falls: { Fall } }

-- An island's grass discs (upright cylinders named Grass), the biggest first: its centre.
function IslandDress.discs(island: any): { Disc }
	local found = {}
	for _, part in island:GetDescendants() do
		if part:IsA("Part") and part.Name == "Grass" and part.Shape.Name == "Cylinder" then
			local cf = part.CFrame
			if math.abs(cf.RightVector.Y) > 0.99 then -- a cylinder's axis is its X
				local p = cf.Position
				local top = p.Y + part.Size.X / 2
				table.insert(found, { x = p.X, z = p.Z, top = top, radius = part.Size.Y / 2 })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.radius > b.radius
	end)
	return found
end

-- How far the island's grass reaches from its centre along `angle` (the discs' union).
function IslandDress.reach(discs: { Disc }, angle: number): number
	local c, dx, dz, far = discs[1], math.cos(angle), math.sin(angle), 0
	for _, d in discs do
		local ox, oz = d.x - c.x, d.z - c.z
		local along = ox * dx + oz * dz
		local gap = d.radius * d.radius - (ox * ox + oz * oz) + along * along
		if gap >= 0 then
			far = math.max(far, along + math.sqrt(gap))
		end
	end
	return far
end

-- The dressing for one island: `others` are the other islands' centres (bridges head there).
function IslandDress.plan(
	discs: { Disc },
	others: { { x: number, z: number } },
	random: () -> number,
	samples: number
): Plan
	local c, top = discs[1], -math.huge
	for _, d in discs do
		top = math.max(top, d.top)
	end
	local step, offset = 2 * math.pi / samples, random() * 2 * math.pi / samples
	local cliffs, open = {}, {}
	for k = 0, samples - 1 do
		local angle = offset + k * step
		local reach = IslandDress.reach(discs, angle)
		for t, tier in IslandDress.TIERS do
			local r = reach - tier.inset * (0.7 + 0.6 * random())
			local h = tier.height * (0.7 + 0.6 * random())
			table.insert(cliffs, {
				tier = t,
				angle = angle,
				x = c.x + math.cos(angle) * r,
				y = top - tier.drop - h / 2,
				z = c.z + math.sin(angle) * r,
				width = r * step * 1.2, -- overlap the neighbours: no gaps in the face
				height = h,
				lean = (random() - 0.5) * 16,
			})
		end
		local clear = true
		for _, o in others do
			local heading = math.atan2(o.z - c.z, o.x - c.x)
			local off = math.abs((angle - heading + math.pi) % (2 * math.pi) - math.pi)
			clear = clear and off > math.rad(IslandDress.CLEAR)
		end
		if clear then
			table.insert(open, { angle = angle, reach = reach })
		end
	end
	-- Waterfalls on open edges, spread round the island rather than side by side.
	local falls, first = {}, math.floor(random() * #open)
	for f = 0, math.min(IslandDress.FALLS, #open) - 1 do
		local edge = open[(first + math.floor(f * #open / IslandDress.FALLS)) % #open + 1]
		local x, z = math.cos(edge.angle), math.sin(edge.angle)
		local at = edge.reach + IslandDress.FALL.out
		table.insert(falls, { angle = edge.angle, x = c.x + x * at, z = c.z + z * at, top = top })
	end
	return { cliffs = cliffs, falls = falls }
end

return IslandDress
