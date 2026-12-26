-- The Patchwork Sky (#981): while the event is on, the Iron Sovereign tears up the islands and
-- stitches them into a war-world; when it ends everything goes back. `plan` is pure (Lune
-- specs cover it); `rbx` is Roblox (or Lune's roblox) for the CFrame and Vector3 maths.
local Patchwork = {}

Patchwork.TILT = 10 -- degrees at most...
Patchwork.EDGE = 40 -- ...and never so much that an island's rim moves more than this
Patchwork.LIFT = 20 -- studs up or down
Patchwork.SLOPE = math.rad(25) -- seam ramps stay walkable
Patchwork.STITCH = { height = 45, step = 90, zig = 14 } -- sky stitches above the routes
Patchwork.FORTRESS = { x = 0, y = 260, z = 300 } -- the deck's top, over the hub
-- Floating chunks spiral down from the fortress toward the hub, an easy glide (4:1) apart.
Patchwork.CHUNKS = { "checker", "lava", "ice", "candy", "quilt" }
Patchwork.SPIRAL = { radius = 150, out = 30, turn = 0.35, drop = 30 }

-- island: { id, pivot (CFrame), centre (Vector3), radius, anchor (Vector3: its landing) }
-- bridge end: { island, at (Vector3 on the bridge), toward (flat unit vector into the island) }
export type Island = { id: number, pivot: any, centre: any, radius: number, anchor: any }
export type End = { island: number, at: any, toward: any }

-- A deterministic roll in [-1, 1) for one island and one quantity.
local function roll(seed: number, id: number, k: number): number
	local h = (seed + id * 7919 + k * 104729) % 2147483646 + 1
	for _ = 1, 4 do
		h = h * 48271 % 2147483647
	end
	return h / 2147483647 * 2 - 1
end

function Patchwork.seed(id: string): number
	local h = 0
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 2147483647
	end
	return h
end

-- The world-space move for one island (its new pivot is `move * pivot`): a tilt about its
-- centre, on a seeded heading, then a seeded lift.
function Patchwork.move(rbx: any, seed: number, island: Island): any
	local rim = math.asin(math.min(1, Patchwork.EDGE / math.max(island.radius, 1)))
	local tilt = roll(seed, island.id, 1) * math.min(math.rad(Patchwork.TILT), rim)
	local spin = rbx.CFrame.Angles(0, roll(seed, island.id, 2) * math.pi, 0)
	local lift = rbx.Vector3.new(0, roll(seed, island.id, 3) * Patchwork.LIFT, 0)
	local c = island.centre
	return rbx.CFrame.new(c + lift)
		* spin
		* rbx.CFrame.Angles(tilt, 0, 0)
		* spin:Inverse()
		* rbx.CFrame.new(-c)
end

-- A flat strip from `a` to `b` (its top surface on the line): CFrame and length.
-- (Yaw then pitch, not CFrame.lookAt, so Lune and Roblox agree.)
local function strip(rbx: any, a: any, b: any): { cf: any, length: number }
	local d, angles = b - a, rbx.CFrame.Angles
	local face = angles(0, math.atan2(-d.X, -d.Z), 0) * angles(math.asin(d.Unit.Y), 0, 0)
	return {
		cf = rbx.CFrame.new((a + b) / 2) * face * rbx.CFrame.new(0, -0.5, 0),
		length = d.Magnitude,
	}
end

-- A walkable seam ramp from a bridge end to where the island's ground there moved: up from
-- back along the bridge when the island rose, down onto the island when it sank.
function Patchwork.ramp(rbx: any, move: any, at: any, toward: any): { cf: any, length: number }?
	local q = move * at
	local dy = q.Y - at.Y
	if math.abs(dy) < 1 then
		return nil
	end
	local run = toward * (math.abs(dy) / math.tan(Patchwork.SLOPE))
	if dy > 0 then
		return strip(rbx, at - run, q)
	end
	return strip(rbx, at, q + run)
end

-- Neon zigzag stitches high above the line from island anchor `a` to `b`.
function Patchwork.stitches(rbx: any, a: any, b: any): { { cf: any, length: number } }
	local s, out = Patchwork.STITCH, {}
	local up = rbx.Vector3.new(0, s.height, 0)
	a, b = a + up, b + up
	local n = math.max(2, math.floor((b - a).Magnitude / s.step))
	local side = (b - a):Cross(rbx.Vector3.new(0, 1, 0)).Unit * s.zig
	local last = a
	for k = 1, n do
		local p = a + (b - a) * (k / n)
		p = if k == n then p elseif k % 2 == 1 then p + side else p - side
		table.insert(out, strip(rbx, last, p))
		last = p
	end
	return out
end

-- The fortress pivot and the chunks' CFrames, spiralling down from it on a seeded heading.
function Patchwork.sky(rbx: any, seed: number): (any, { { kind: string, cf: any } })
	local f, s = Patchwork.FORTRESS, Patchwork.SPIRAL
	local start, chunks = roll(seed, 0, 4) * math.pi, {}
	for k, kind in Patchwork.CHUNKS do
		local a, r = start + k * s.turn, s.radius + k * s.out
		local at = rbx.Vector3.new(f.x + math.cos(a) * r, f.y - k * s.drop, f.z + math.sin(a) * r)
		table.insert(chunks, { kind = kind, cf = rbx.CFrame.new(at) })
	end
	return rbx.CFrame.new(f.x, f.y, f.z), chunks
end

-- Everything to build while the event is `on`, or nil (nothing changes) when it is off or
-- the spec has no event. Each island keeps its `from` pivot so the restore puts it back exactly.
function Patchwork.plan(
	rbx: any,
	config: any,
	on: boolean,
	islands: { Island },
	ends: { End }
): any?
	local spec: any = config
	if not (on and spec.event) then
		return nil
	end
	local seed, moved, byId = Patchwork.seed(spec.event.id or "event"), {}, {}
	local ordered = table.clone(islands)
	table.sort(ordered, function(a, b)
		return a.id < b.id
	end)
	local stitches, ramps = {}, {}
	for i, island in ordered do
		local move = Patchwork.move(rbx, seed, island)
		local entry = { id = island.id, move = move, from = island.pivot, to = move * island.pivot }
		table.insert(moved, entry)
		byId[island.id] = entry
		local prev = ordered[i - 1]
		if prev then -- neighbours by id: the routes run 1-2, 2-3, ...
			local a = byId[prev.id].move * prev.anchor
			for _, piece in Patchwork.stitches(rbx, a, move * island.anchor) do
				table.insert(stitches, piece)
			end
		end
	end
	for _, e in ends do
		local ramp = byId[e.island] and Patchwork.ramp(rbx, byId[e.island].move, e.at, e.toward)
		if ramp then
			table.insert(ramps, ramp)
		end
	end
	local fortress, chunks = Patchwork.sky(rbx, seed)
	local out = { islands = moved, ramps = ramps, stitches = stitches }
	out.fortress, out.chunks = fortress, chunks
	return out
end

-- Builders (Roblox or Lune instances). Every part is anchored; `rgb` is 0-255.
local function part(
	rbx: any,
	parent: any,
	name: string,
	size: any,
	cf: any,
	rgb: { number },
	mat: string
)
	local p = rbx.Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
	p.Color, p.Material = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3]), rbx.Enum.Material[mat]
	p.TopSurface, p.BottomSurface = rbx.Enum.SurfaceType.Smooth, rbx.Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function disc(rbx: any, parent: any, name: string, d: number, h: number, cf: any, rgb, mat)
	local p = part(
		rbx,
		parent,
		name,
		rbx.Vector3.new(h, d, d),
		cf * rbx.CFrame.Angles(0, 0, math.pi / 2),
		rgb,
		mat
	)
	p.Shape = rbx.Enum.PartType.Cylinder
	return p
end

-- The Iron Sovereign's fortress island: a DiamondPlate deck (its top is the pivot the raid
-- uses), a CorrodedMetal underside and battlements, and a saucepan-shaped tower.
function Patchwork.fortress(rbx: any, parent: any, cf: any): any
	local at, v = rbx.CFrame.new, rbx.Vector3.new
	local model = rbx.Instance.new("Model")
	model.Name = "SovereignFortress"
	local plate, rust, steel = { 130, 135, 145 }, { 96, 84, 78 }, { 165, 170, 180 }
	disc(rbx, model, "Deck", 170, 4, cf * at(0, -2, 0), plate, "DiamondPlate")
	for i, d in { 150, 110, 60 } do -- the underside narrows to a rusty point
		disc(rbx, model, "Underside", d, 12, cf * at(0, -4 - i * 11, 0), rust, "CorrodedMetal")
	end
	for i = 1, 12 do
		local a = 2 * math.pi * i / 12
		local spot = cf * at(math.cos(a) * 82, 3, math.sin(a) * 82) * rbx.CFrame.Angles(0, -a, 0)
		part(rbx, model, "Battlement", v(4, 6, 12), spot, rust, "CorrodedMetal")
	end
	local pan = cf * at(0, 0, -62) -- the saucepan tower, its handle sticking out over the edge
	disc(rbx, model, "Saucepan", 30, 40, pan * at(0, 20, 0), steel, "DiamondPlate")
	disc(rbx, model, "PanRim", 33, 2, pan * at(0, 40, 0), steel, "Metal")
	disc(rbx, model, "PanInside", 27, 1, pan * at(0, 40.6, 0), { 40, 40, 48 }, "Metal")
	part(
		rbx,
		model,
		"PanHandle",
		v(6, 4, 40),
		pan * at(0, 34, -34),
		{ 50, 45, 45 },
		"CorrodedMetal"
	)
	model.WorldPivot = cf
	model:AddTag("SovereignFortress")
	model.Parent = parent
	return model
end

-- One floating chunk of mismatched world (its top at `cf`) with a Neon `Beacon` on it.
function Patchwork.chunk(rbx: any, parent: any, kind: string, cf: any): any
	local at, v = rbx.CFrame.new, rbx.Vector3.new
	local model = rbx.Instance.new("Model")
	model.Name = `Chunk_{kind}`
	if kind == "checker" then
		for i = 0, 15 do
			local x, z = i % 4, i // 4
			local rgb = if (x + z) % 2 == 0 then { 20, 20, 24 } else { 240, 240, 240 }
			part(
				rbx,
				model,
				"Tile",
				v(10, 8, 10),
				cf * at(x * 10 - 15, -4, z * 10 - 15),
				rgb,
				"SmoothPlastic"
			)
		end
	elseif kind == "candy" or kind == "quilt" then
		local colours = if kind == "candy"
			then { { 255, 120, 190 }, { 255, 250, 250 } }
			else { { 70, 90, 160 }, { 200, 80, 60 }, { 230, 190, 70 }, { 90, 150, 90 } }
		for i = 0, 3 do
			local rgb, mat =
				colours[i % #colours + 1], if kind == "candy" then "SmoothPlastic" else "Fabric"
			part(rbx, model, "Patch", v(10, 8, 40), cf * at(i * 10 - 15, -4, 0), rgb, mat)
		end
	else
		local lava = kind == "lava"
		local rgb, mat =
			if lava then { 255, 110, 30 } else { 170, 220, 255 },
			if lava then "CrackedLava" else "Ice"
		part(rbx, model, "Slab", v(40, 8, 40), cf * at(0, -4, 0), rgb, mat)
	end
	local beacon =
		part(rbx, model, "Beacon", v(2, 14, 2), cf * at(0, 7, 0), { 120, 255, 140 }, "Neon")
	beacon.CanCollide = false
	model:AddTag("PatchworkChunk")
	model.Parent = parent
	return model
end

-- The stormy purple and green sky; `apply` saves what it replaces and puts it back.
Patchwork.SKY = {
	Atmosphere = {
		Density = 0.45,
		Offset = 0.2,
		Haze = 2.6,
		Glare = 0.4,
		Color = { 120, 70, 170 },
		Decay = { 70, 200, 120 },
	},
	ColorCorrectionEffect = {
		TintColor = { 215, 190, 255 },
		Saturation = 0.3,
		Contrast = 0.15,
		Brightness = -0.04,
	},
	Lighting = { ClockTime = 17.4, Brightness = 1.6, OutdoorAmbient = { 110, 80, 150 } },
}

local function set(rbx: any, into: any, props: { [string]: any }): { [string]: any }
	local was = {}
	for key, value in props do
		was[key] = into[key]
		into[key] = if type(value) == "table"
			then rbx.Color3.fromRGB(value[1], value[2], value[3])
			else value
	end
	return was
end

-- Builds `plan` into the world; returns the restore, which puts every island, landing and
-- Lighting value back and removes all it built. found: { models = { [id]: Model }, landings =
-- { { zone, part } } }.
function Patchwork.apply(rbx: any, plan: any, found: any, lighting: any, parent: any): () -> ()
	local root, moves = rbx.Instance.new("Folder"), {}
	root.Name = "PatchworkSky"
	for _, island in plan.islands do
		moves[island.id] = island.move
		found.models[island.id]:PivotTo(island.to)
	end
	local landed = {}
	for _, landing in found.landings do
		local cf, move = landing.part.CFrame, moves[landing.zone]
		if move then
			landed[landing.part] = cf
			landing.part.CFrame = rbx.CFrame.new(move * cf.Position) * cf.Rotation
		end
	end
	for _, piece in plan.ramps do
		part(
			rbx,
			root,
			"SeamRamp",
			rbx.Vector3.new(10, 1, piece.length),
			piece.cf,
			{ 90, 255, 150 },
			"Neon"
		)
	end
	for i, piece in plan.stitches do
		local rgb = if i % 2 == 0 then { 170, 80, 255 } else { 90, 255, 150 }
		local p =
			part(rbx, root, "Seam", rbx.Vector3.new(1.2, 1.2, piece.length), piece.cf, rgb, "Neon")
		p.CanCollide, p.CanTouch, p.CastShadow = false, false, false
	end
	Patchwork.fortress(rbx, root, plan.fortress)
	local ladder = rbx.Instance.new("TrussPart") -- climb from the hub to the fortress deck
	ladder.Name, ladder.Anchored, ladder.Size = "StitchLadder", true, rbx.Vector3.new(2, 190, 2)
	ladder.CFrame, ladder.Parent = plan.fortress * rbx.CFrame.new(0, -94, 88), root
	for _, chunk in plan.chunks do
		Patchwork.chunk(rbx, root, chunk.kind, chunk.cf)
	end
	local stashed, made = {}, {}
	for _, child in lighting:GetChildren() do
		if child:IsA("Atmosphere") or child:IsA("ColorCorrectionEffect") then
			table.insert(stashed, child)
			child.Parent = nil
		end
	end
	for class, props in Patchwork.SKY do
		if class ~= "Lighting" then
			local effect = rbx.Instance.new(class)
			effect.Name = `Patchwork{class}`
			set(rbx, effect, props)
			effect.Parent = lighting
			table.insert(made, effect)
		end
	end
	local light = set(rbx, lighting, Patchwork.SKY.Lighting)
	root.Parent = parent
	return function()
		for _, island in plan.islands do
			found.models[island.id]:PivotTo(island.from)
		end
		for landing, cf in landed do
			landing.CFrame = cf
		end
		for _, effect in made do
			effect:Destroy()
		end
		for _, child in stashed do
			child.Parent = lighting
		end
		for key, value in light do
			lighting[key] = value
		end
		root:Destroy()
	end
end

-- The island model a landing part belongs to: its ancestor named "<zone>_...", else the one
-- of that name anywhere in its map (a route's pad sits beside its island, not in it).
function Patchwork.islandOf(part: any, zone: number): any?
	local top, at = nil, part.Parent
	while at and at.Parent do
		if at:IsA("Model") then
			if at.Name:match("^(%d+)_") == tostring(zone) then
				return at
			end
			top = at
		end
		at = at.Parent
	end
	for _, model in if top then top:GetDescendants() else {} do
		if model:IsA("Model") and model.Name:match("^(%d+)_") == tostring(zone) then
			return model
		end
	end
	return nil
end

-- The map's islands, their landing pads and the bridge ends, from the Spawn and ZoneSpawn
-- tags (`zone` attribute; the hub is zone 1). A pad's "Route_<a>_<b>" folder is its bridge:
-- the pad is its end on b, its deck part nearest a's anchor the end on a.
function Patchwork.gather(tagged: (string) -> { any }, skip: any): (any, any, any)
	local found, islands, ends, anchors = { models = {}, landings = {} }, {}, {}, {}
	local function add(zone: number, part: any, anchor: any)
		local model = Patchwork.islandOf(part, zone)
		if model and not found.models[zone] then
			local box, size = model:GetBoundingBox()
			found.models[zone], anchors[zone] = model, anchor
			local centre, radius = Vector3.new(box.X, anchor.Y, box.Z), math.max(size.X, size.Z) / 2
			local entry = { id = zone, pivot = model:GetPivot(), centre = centre, radius = radius }
			entry.anchor = anchor
			table.insert(islands, entry)
		end
	end
	local function mapped(tag: string): { any }
		local out = {}
		for _, part in tagged(tag) do
			if part:IsA("BasePart") and not part:IsDescendantOf(skip) then
				table.insert(out, part)
			end
		end
		return out
	end
	local spawns, sum = mapped("Spawn"), Vector3.zero
	for _, part in spawns do
		sum += part.Position
	end
	if spawns[1] then
		add(1, spawns[1], sum / #spawns)
	end
	local pads = mapped("ZoneSpawn")
	for _, pad in pads do
		local zone = pad:GetAttribute("zone")
		if type(zone) == "number" then
			add(zone, pad, pad.Position)
			table.insert(found.landings, { zone = zone, part = pad })
		end
	end
	local function top(part: any): any
		return part.Position + Vector3.new(0, part.Size.Y / 2, 0)
	end
	for _, pad in pads do
		local a, b = pad.Parent.Name:match("^Route_(%d+)_(%d+)$")
		local from = anchors[tonumber(a) or 0]
		local best, bestD = nil, math.huge
		for _, deck in if from then pad.Parent:GetDescendants() else {} do
			local d = deck:IsA("BasePart")
				and deck.Size.X * deck.Size.Z >= 16
				and (deck.Position - from).Magnitude
			if d and d < bestD then
				best, bestD = deck, d
			end
		end
		local flat = best and (top(pad) - top(best)) * Vector3.new(1, 0, 1)
		if flat and flat.Magnitude > 1 then
			table.insert(ends, { island = tonumber(b), at = top(pad), toward = flat.Unit })
			table.insert(ends, { island = tonumber(a), at = top(best), toward = -flat.Unit })
		end
	end
	return islands, ends, found
end

-- While the event is on the world is the Patchwork Sky; re-checked every 30 s, it transforms
-- or restores when that flips. `skip` is the template's own world (not the map's islands).
function Patchwork.start(Config: any, Rules: any, rbx: any, skip: any)
	local CollectionService = game:GetService("CollectionService")
	local islands, ends, found = Patchwork.gather(function(tag)
		return CollectionService:GetTagged(tag)
	end, skip)
	local restore: (() -> ())? = nil
	local function check()
		local on = Rules.event(Config, os.time(), game.PlaceId)
		if on and not restore then
			local plan = Patchwork.plan(rbx, Config, on, islands, ends)
			restore = plan
				and Patchwork.apply(rbx, plan, found, game:GetService("Lighting"), workspace)
		elseif not on and restore then
			restore()
			restore = nil
		end
	end
	check()
	task.spawn(function()
		while true do
			task.wait(30)
			check()
		end
	end)
end

return Patchwork
