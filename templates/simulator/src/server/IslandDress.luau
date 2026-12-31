--!strict
-- Island dressing (#1168): layered, irregular rock cliffs under a hand-built island's grass rim
-- and waterfalls spilling off its edges, so the floating islands read as rock with depth rather
-- than flat discs. `plan` is pure and seeded (Lune specs); `build` puts it in a `Dress` model
-- inside the island, so the Patchwork Sky tilts it with the island and its undo puts it back.
local Landmarks = require("./Landmarks")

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

-- Builds a plan into `island` as Dress/Cliffs and Dress/Waterfalls; decor only, so no collision.
function IslandDress.build(plan: Plan, rbx: any, island: any): any
	local v, cf = rbx.Vector3.new, rbx.CFrame
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		return m
	end
	local function part(into: any, name: string, size: any, at: any, rgb: { number }): any
		local p = rbx.Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, at
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
		p.Parent = into
		return p
	end
	local function facing(x: number, y: number, z: number, angle: number): any
		return cf.new(x, y, z) * cf.Angles(0, -angle - math.pi / 2, 0) -- LookVector points out
	end
	local dress = model("Dress", island)
	local cliffs, falls = model("Cliffs", dress), model("Waterfalls", dress)
	for _, s in plan.cliffs do
		local tier = IslandDress.TIERS[s.tier]
		local at = facing(s.x, s.y, s.z, s.angle) * cf.Angles(math.rad(s.lean), 0, 0)
		local slab =
			part(cliffs, "Cliff", v(s.width, s.height, tier.depth), at, IslandDress.ROCK[s.tier])
		slab.Material = rbx.Enum.Material.Slate
	end
	local w = IslandDress.FALL
	for i, f in plan.falls do
		local fall = model(`Waterfall_{i}`, falls)
		local edge = facing(f.x, f.top, f.z, f.angle)
		local sheet = part(
			fall,
			"Sheet",
			v(w.width, w.height, 1),
			edge * cf.new(0, -w.height / 2, -0.5),
			IslandDress.WATER
		)
		sheet.Material, sheet.Transparency = rbx.Enum.Material.Glass, 0.25
		local stream = edge * cf.new(0, 0.15, w.stream / 2)
		part(fall, "Stream", v(w.width * 0.8, 0.3, w.stream), stream, IslandDress.WATER).Material =
			rbx.Enum.Material.Glass
		local mist =
			part(fall, "Mist", v(1, 1, 1), edge * cf.new(0, -w.height, -1), IslandDress.WATER)
		mist.Transparency = 1
		local spray = rbx.Instance.new("ParticleEmitter")
		spray.Rate, spray.Lifetime, spray.Speed =
			4, rbx.NumberRange.new(2, 3), rbx.NumberRange.new(2)
		spray.Size, spray.Transparency = rbx.NumberSequence.new(10), rbx.NumberSequence.new(0.6)
		spray.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft spray, not sparkles
		spray:AddTag("WorldFx") -- client/WorldFx turns it off under Lite (#1569)
		spray.Parent = mist
	end
	return dress
end

-- Dresses every island Model in `zones`, each seeded from the game's slug and its name. `also`
-- are more bridge ends to keep waterfalls off (the arcade plaza's, beside a hand-built map).
function IslandDress.dress(
	zones: any,
	rbx: any,
	MapKit: any,
	slug: string,
	also: { { x: number, z: number } }?
): number
	local islands, centres = {}, {}
	for _, island in zones:GetChildren() do
		local discs = island:IsA("Model") and IslandDress.discs(island)
		if discs and #discs > 0 then
			table.insert(islands, { model = island, discs = discs })
			table.insert(centres, { x = discs[1].x, z = discs[1].z })
		end
	end
	local parts = 0
	for i, island in islands do
		local others = table.clone(centres)
		table.remove(others, i)
		table.move(also or {}, 1, #(also or {}), #others + 1, others)
		local hub = island.model:FindFirstChildWhichIsA("SpawnLocation", true) ~= nil
		local random = MapKit.random(MapKit.seed(`{slug}/{island.model.Name}`))
		local samples = if hub then IslandDress.HUB_SAMPLES else IslandDress.SAMPLES
		local plan = IslandDress.plan(island.discs, others, random, samples)
		local dress = IslandDress.build(plan, rbx, island.model)
		-- Windmills and stalls (#1168) on grass left open, the waterfalls' streams included.
		local blocked = Landmarks.blocked(island.model, island.discs[1].top)
		local kinds = if hub then Landmarks.HUB else Landmarks.ISLAND
		local pieces =
			Landmarks.plan(island.discs, IslandDress.reach, blocked, others, random, kinds)
		local sails = Landmarks.SAILS[(i - 1) % #Landmarks.SAILS + 1]
		for _, part in Landmarks.build(pieces, rbx, dress, sails):GetDescendants() do
			parts += if part:IsA("BasePart") then 1 else 0
		end
		parts += #plan.cliffs + 3 * #plan.falls
	end
	return parts
end

-- The map's own authored emitters (#1569: the zones' wind streaks and petals, the forge's
-- smoke, the crystals' sparkles) loop forever but were never tagged, so Effects: Lite never
-- reached them. Tags each untagged one for client/WorldFx; returns how many it tagged.
-- The map's 30 authored PointLights join them, so Lite and the light budget reach them too.
IslandDress.FX = {
	ParticleEmitter = true,
	Sparkles = true,
	Smoke = true,
	Fire = true,
	PointLight = true,
	SpotLight = true,
	SurfaceLight = true,
}
function IslandDress.tagFx(root: any): number
	local tagged = 0
	for _, node in root:GetDescendants() do
		if IslandDress.FX[node.ClassName] and not node:HasTag("WorldFx") then
			node:AddTag("WorldFx")
			tagged += 1
		end
	end
	return tagged
end

return IslandDress
