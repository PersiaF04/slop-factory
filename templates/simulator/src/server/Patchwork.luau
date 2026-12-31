--!strict
-- The Patchwork Sky (#981, #1311): while the event is on, the server pulls every hand-built
-- island in round the hub and sews them into one war-world (SkyQuilt), then puts every part
-- back. `plan` is pure (Lune specs); `nodes` are the islands in zone order with their landing
-- points (`fixed` ones, like the arcade plaza, are stitched in but never moved).
local PatchworkFlight = require("./PatchworkFlight")
local PatchworkEchoes = require("./PatchworkEchoes")
local PatchworkSeams = require("./PatchworkSeams")
local RaidWorld = require("./RaidWorld") -- the raid deck's scale and its grow
-- SkyQuilt lives in ReplicatedStorage.Simulator in Roblox; Lune specs load the source copy.
local SkyQuilt = if game
	then require(game:GetService("ReplicatedStorage").Simulator.SkyQuilt)
	else require("../shared/SkyQuilt")

local Patchwork = {}

Patchwork.CHECK = 1 -- seconds between event checks: the launch and end flip within a heartbeat
Patchwork.PLAZA = 110 -- studs (#1756: the 108 plaza's AFK cloud reaches 106 out) round the arcade plaza (and its AFK cloud) the quilt keeps clear
Patchwork.SEGMENTS = 12 -- zigzag planks per seam
Patchwork.ZIG = 18 -- how far each zigzag corner swings off the straight line
Patchwork.SLOPE = 30 -- degrees: the steepest plank a seam may have, or it isn't laid
-- The Iron Sovereign's keep over the hub; the raid (RaidWorld) centres on its deck at y + 2.
Patchwork.FORTRESS = { x = 0, y = 260, z = 300, scale = RaidWorld.SCALE } -- grown, #1756
-- Floating chunks of mismatched worlds, each a 3x3 quilt of two-tone patches with a Beacon,
-- in a chain stepping down off the fortress's front (+Z): a glide from one to the next.
Patchwork.CHUNKS = {
	{
		kind = "Checker",
		material = "SmoothPlastic",
		colours = { { 245, 245, 245 }, { 30, 30, 35 } },
	},
	{ kind = "Lava", material = "CrackedLava", colours = { { 255, 110, 30 }, { 120, 30, 20 } } },
	{ kind = "Ice", material = "Ice", colours = { { 190, 230, 255 }, { 240, 250, 255 } } },
	{
		kind = "Candy",
		material = "SmoothPlastic",
		colours = { { 255, 120, 190 }, { 255, 250, 250 } },
	},
	{ kind = "Quilt", material = "Fabric", colours = { { 60, 170, 160 }, { 230, 180, 60 } } },
}
-- studs out from the keep, apart, down; `first` clears the grown deck's 99-stud half (#1756)
Patchwork.CHAIN = { first = 130, step = 60, drop = 14 }

export type Point = { x: number, y: number, z: number }
-- `centre`, `radius` and `ground` (Patchwork.find) give the quilt the island's middle, a circle
-- its ground lies inside, and a probe for that ground; the quilt measures its shore with them.
export type Node = {
	name: string,
	at: Point,
	fixed: boolean?,
	centre: Point?,
	radius: number?,
	ground: ((x: number, z: number) -> number?)?,
}

-- A walkable zigzag from `a` to `b`: SEGMENTS + 1 corners, alternately swung off the line.
function Patchwork.zigzag(a: Point, b: Point): { Point }
	local dx, dz = b.x - a.x, b.z - a.z
	local flat = math.max(math.sqrt(dx * dx + dz * dz), 1e-6)
	local sx, sz = -dz / flat, dx / flat -- sideways, level
	local points = {}
	for k = 0, Patchwork.SEGMENTS do
		local f = k / Patchwork.SEGMENTS
		local swing = if k == 0 or k == Patchwork.SEGMENTS
			then 0
			else (if k % 2 == 1 then 1 else -1) * Patchwork.ZIG
		points[k + 1] = {
			x = a.x + dx * f + sx * swing,
			y = a.y + (b.y - a.y) * f,
			z = a.z + dz * f + sz * swing,
		}
	end
	return points
end

-- Whether every plank between consecutive corners is walkable (no steeper than SLOPE).
function Patchwork.walkable(points: { Point }): boolean
	local most = math.tan(math.rad(Patchwork.SLOPE))
	for k = 2, #points do
		local a, b = points[k - 1], points[k]
		local run = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
		if math.abs(b.y - a.y) > run * most then
			return false
		end
	end
	return true
end

-- The transformation while the event is on, or nil: no event block, outside the window, or
-- no hand-built island to move. Seeded from the event id, so every server builds the same world.
function Patchwork.plan(
	config: any,
	Rules: any,
	now: number,
	placeId: number?,
	nodes: { Node }
): any?
	local moving = false
	for _, node in nodes do
		moving = moving or not node.fixed
	end
	if not config.event or not (Rules.event(config, now, placeId)) or not moving then
		return nil
	end
	local seed = tostring(config.event.id or config.event.currency)
	local function patch(node: Node): any
		local p: any = { name = node.name, centre = node.centre or node.at, level = node.at.y }
		p.radius, p.ground, p.fixed = node.radius or 0, node.ground, node.fixed
		local level, radius = SkyQuilt.shore(p)
		p.level, p.radius = level or p.level, radius or p.radius
		return p
	end
	local hub, plaza, patches = nil :: Node?, nil :: Node?, {}
	for _, node in nodes do
		if node.fixed then
			plaza = plaza or node
		elseif hub then
			table.insert(patches, patch(node))
		else
			hub = node
		end
	end
	local centre, seams = patch(hub :: Node), {}
	if plaza then -- the plaza opens the ring where it stands; its zigzag seam joins the hub
		local fixed = patch(plaza)
		fixed.radius = math.max(fixed.radius, Patchwork.PLAZA)
		table.insert(patches, 1, fixed)
		local seam = Patchwork.zigzag(plaza.at, (hub :: Node).at)
		if Patchwork.walkable(seam) then -- a plaza stacked too steeply gets no seam
			table.insert(seams, seam)
		end
	end
	for _, look in PatchworkEchoes.KINDS do -- the worlds of other places close the ring
		local c, level = centre.centre, centre.level
		local echo =
			{ name = `Echo{look.kind}`, centre = { x = c.x, y = level, z = c.z }, echo = look }
		echo.radius, echo.level = look.radius + SkyQuilt.STEP * 4, level
		echo.ground = PatchworkEchoes.ground(c, look.radius, level)
		table.insert(patches, echo)
	end
	local placed, islands, echoes = SkyQuilt.ring(seed, centre, patches), {}, {}
	local circles = {} -- where the fused patches now lie: the map's dressing there steps aside
	for i, p in patches do
		local to, c = placed[i], p.centre
		if not p.fixed then
			table.insert(circles, { x = to.x, z = to.z, r = p.radius })
		end
		if p.echo then -- its disc's top middle, where the ring set it
			table.insert(echoes, { look = p.echo, at = to })
		elseif not p.fixed then
			islands[p.name] = { shift = { x = to.x - c.x, y = to.y - c.y, z = to.z - c.z } }
		end
	end
	local f, chain, chunks = Patchwork.FORTRESS, Patchwork.CHAIN, {}
	for c, look in Patchwork.CHUNKS do
		local at =
			{ x = f.x, y = f.y + 2 - chain.drop * c, z = f.z + chain.first + chain.step * (c - 1) }
		table.insert(chunks, { look = look, at = at })
	end
	local bridges = SkyQuilt.bridges(centre, patches, placed)
	local plan = { islands = islands, seams = seams, bridges = bridges, chunks = chunks }
	plan.fortress, plan.seed, plan.echoes, plan.circles = f, seed, echoes, circles
	return plan
end

-- Re-checks the event every CHECK seconds (the caller's loop) and flips the world: `apply`
-- builds a plan and returns its undo, which runs once the event is over.
function Patchwork.watch(config: any, Rules: any, placeId: number?, deps: any)
	local self, undo = {}, nil :: (() -> ())?
	function self.tick(now: number)
		local on = Rules.event(config, now, placeId)
		if on and not undo then
			local plan = Patchwork.plan(config, Rules, now, placeId, deps.nodes())
			undo = plan and deps.apply(plan)
		elseif not on and undo then
			undo()
			undo = nil
		end
	end
	function self.on(): boolean
		return undo ~= nil
	end
	return self
end

-- Records `props` on every item and returns a function that writes them all back exactly.
function Patchwork.save(items: { any }, props: { string }): () -> ()
	local saved = {}
	for i, item in items do
		saved[i] = {}
		for _, prop in props do
			saved[i][prop] = item[prop]
		end
	end
	return function()
		for i, item in items do
			for _, prop in props do
				item[prop] = saved[i][prop]
			end
		end
	end
end

-- The Patchwork Sky's light: a bright afternoon, a pale violet haze with a mint horizon and a
-- light grade, so the world's own colours read on a phone (#1168; brighter, Persia 12-27).
Patchwork.SKY = {
	lighting = { ClockTime = 14, Brightness = 3, ExposureCompensation = 0.25 },
	atmosphere = { Density = 0.22, Haze = 0.6, Glare = 0.2 },
	haze = { 214, 200, 255 },
	horizon = { 170, 240, 200 },
	grade = { tint = { 250, 248, 255 }, Contrast = 0.06, Saturation = 0.22 },
}
Patchwork.SEAM = { { 120, 255, 140 }, { 190, 90, 255 } } -- neon stitches, alternating
Patchwork.IRON, Patchwork.DECK = { 150, 155, 165 }, 14 -- the bridges' plate and studs across
Patchwork.PROBE = 400 -- studs above and below an island's landing its ground probe looks
Patchwork.FEET = 12 -- studs below a player's middle that still count as standing on something

-- The hand-built map's islands as plan nodes, from its tags: the hub is the Model holding the
-- Spawn parts, anchored at their middle; zone k is the hub's sibling Model nearest its
-- ZoneSpawn (`zone` attribute k), anchored where that bridge lands; the ZoneSpawn moves with
-- it, so Go still lands on the ground. Parts under `skip` (the template's own world) don't
-- count; `arcade` (the plaza's top) is stitched in first. `models` maps a name to what moves.
-- `probe` (island, height) gives an island's ground probe; play passes a raycast (start).
function Patchwork.find(
	tags: any,
	rbx: any,
	skip: any?,
	arcade: any?,
	probe: ((any, number) -> (number, number) -> number?)?
): ({ Node }, { [string]: { any } }, { any })
	local function tagged(tag: string): { any }
		local found = {}
		for _, item in tags:GetTagged(tag) do
			if item:IsA("BasePart") and not (skip and item:IsDescendantOf(skip)) then
				table.insert(found, item)
			end
		end
		return found
	end
	local nodes, models = {}, {} :: { [string]: { any } }
	local function add(name: string, at: any, moves: { any }?) -- nothing moves: fixed
		local node: Node = { name = name, at = { x = at.X, y = at.Y, z = at.Z }, fixed = not moves }
		table.insert(nodes, node)
		if not moves then
			return
		end
		local moving = moves :: { any }
		models[name] = moving
		-- its middle, the circle round its ground (stray far props don't stretch it), its probe
		local island, parts, radius = moving[1], {}, 0
		for _, child in island:GetChildren() do
			if string.match(child.Name, "Ground$") or child.Name == "Dress" then
				for _, part in child:GetDescendants() do
					table.insert(parts, part)
				end
			end
		end
		local c, flat = island.WorldPivot.Position, rbx.Vector3.new(1, 0, 1)
		for _, part in if #parts > 0 then parts else island:GetDescendants() do
			local p = part:IsA("BasePart") and (part.CFrame.Position - c) * flat
			radius = if p then math.max(radius, p.Magnitude + part.Size.Magnitude / 2) else radius
		end
		node.centre, node.radius = { x = c.X, y = c.Y, z = c.Z }, radius
		node.ground = probe and probe(island, at.Y)
	end
	local spawns = tagged("Spawn")
	local hub = spawns[1] and spawns[1]:FindFirstAncestorWhichIsA("Model")
	if not hub or not hub.Parent then
		return {}, {}, {}
	end
	if arcade then
		add("Arcade", arcade)
	end
	local sum, up = rbx.Vector3.zero, rbx.Vector3.yAxis
	for _, spawn in spawns do
		sum += spawn.CFrame.Position + spawn.Size * up / 2
	end
	add(hub.Name, sum / #spawns, { hub })
	local pads = tagged("ZoneSpawn")
	table.sort(pads, function(a, b)
		return (a:GetAttribute("zone") or 0) < (b:GetAttribute("zone") or 0)
	end)
	for _, pad in pads do
		local best, far = nil, math.huge
		for _, island in hub.Parent:GetChildren() do
			local d = island:IsA("Model")
				and (island.WorldPivot.Position - pad.CFrame.Position).Magnitude
			if d and d < far and not models[island.Name] then
				best, far = island, d
			end
		end
		if best then
			local moves = if pad:IsDescendantOf(best) then { best } else { best, pad }
			add(best.Name, pad.CFrame.Position + pad.Size * up / 2, moves)
		end
	end
	-- the rest of the map, thing by thing, for apply to set aside: each old route between the
	-- islands (under Bridges), and each piece of dressing (a folder's children)
	local aside, map = {}, hub.Parent.Parent
	for _, child in if map and not map:IsA("Workspace") then map:GetChildren() else {} do
		local always = child.Name == "Bridges"
		for _, thing in if child ~= hub.Parent and child ~= skip then child:GetChildren() else {} do
			for _, each in
				if thing:IsA("Folder") and not always then thing:GetChildren() else { thing }
			do
				table.insert(aside, { thing = each, always = always })
			end
		end
	end
	return nodes, models, aside
end

-- Builds a plan into the world and returns its exact undo. Island parts are anchored, so each
-- one (and each island model's pivot) shifts with its island. `rbx` holds the engine types
-- (@lune/roblox in specs).
function Patchwork.apply(
	plan: any,
	models: { [string]: { any } },
	rbx: any,
	lighting: any,
	parent: any,
	aside: { any }?
): () -> ()
	local v, undos, sky = rbx.Vector3.new, {}, rbx.Instance.new("Folder")
	local grade = rbx.Instance.new("ColorCorrectionEffect")
	sky.Name, grade.Name = "PatchworkSky", "PatchworkGrade"
	grade:AddTag("WorldFx") -- Lite lifts the storm's tint; its atmosphere still turns
	local M, cf = rbx.Enum.Material, rbx.CFrame.new
	local function rgb(c: { number }): any
		return rbx.Color3.fromRGB(c[1], c[2], c[3])
	end
	local function block(into: any, name: string, size: any, at: any, c: { number }, m: any): any
		local part = rbx.Instance.new("Part")
		part.Name, part.Anchored, part.Size, part.CFrame = name, true, size, at
		part.Color, part.Material, part.Parent = rgb(c), m, into
		return part
	end
	local function model(name: string, into: any): any
		local m = rbx.Instance.new("Model")
		m.Name, m.Parent = name, into
		m:AddTag(name)
		return m
	end
	local function undo()
		for i = #undos, 1, -1 do
			undos[i]()
		end
		grade:Destroy()
		sky:Destroy()
	end
	local function build()
		for name, move in plan.islands do
			local parts, pivots, shift = {}, {}, v(move.shift.x, move.shift.y, move.shift.z)
			for _, root in models[name] do
				if root:IsA("Model") then -- its pivot too: the zone sky finds islands by it
					table.insert(pivots, root)
				end
				local all = root:GetDescendants()
				table.insert(all, root)
				for _, part in all do
					if part:IsA("BasePart") then
						table.insert(parts, part)
					end
				end
			end
			table.insert(undos, Patchwork.save(parts, { "CFrame" }))
			table.insert(undos, Patchwork.save(pivots, { "WorldPivot" }))
			for _, part in parts do
				part.CFrame += shift
			end
			for _, root in pivots do
				root.WorldPivot += shift
			end
		end
		-- each Go pad out on an old route joins its island, then the old routes, and any of the
		-- map's dressing a fused patch now lies on, step aside until the storm lifts
		local pads, away = {}, {}
		for _, moves in models do
			for k = 2, #moves do
				table.insert(pads, moves[k])
				table.insert(undos, Patchwork.save({ moves[k] }, { "Parent" }))
				moves[k].Parent = moves[1]
			end
		end
		local circles: { any } = plan.circles or {}
		local function covered(thing: any): boolean
			local all = thing:GetDescendants()
			table.insert(all, thing)
			for _, part in all do
				local p = part:IsA("BasePart") and part.CFrame.Position
				for _, c in circles do
					if p and (p.X - c.x) ^ 2 + (p.Z - c.z) ^ 2 < (c.r + SkyQuilt.GAP) ^ 2 then
						return true
					end
				end
			end
			return false
		end
		for _, each in (aside or {}) :: { any } do
			if not table.find(pads, each.thing) and (each.always or covered(each.thing)) then
				table.insert(away, each.thing)
			end
		end
		table.insert(undos, Patchwork.save(away, { "Parent" }))
		for _, thing in away do
			thing.Parent = nil
		end
		-- the quilt's bridges: iron decks laid rim to rim across the torn gaps, then dressed
		-- as seams (PatchworkSeams)
		for _, bridge in plan.bridges or {} do
			local a, b =
				v(bridge.from.x, bridge.from.y, bridge.from.z),
				v(bridge.to.x, bridge.to.y, bridge.to.z)
			local look = (b - a).Unit -- facing along the span, level side to side
			local side = look:Cross(rbx.Vector3.yAxis).Unit
			local at = rbx.CFrame.fromMatrix((a + b) / 2, side, side:Cross(look), -look)
				* cf(0, -0.5, 0) -- its top meets both rims
			block(
				sky,
				"Bridge",
				v(Patchwork.DECK, 1, (b - a).Magnitude + 8),
				at,
				Patchwork.IRON,
				M.DiamondPlate
			)
			PatchworkSeams.dress(bridge, Patchwork.DECK, function(key: string): number
				return SkyQuilt.unit(plan.seed or "", `{bridge.a}/{bridge.b}/{key}`)
			end, rbx, sky)
		end
		for _, echo in plan.echoes or {} do
			PatchworkEchoes.build(echo.look, echo.at, rbx, sky)
		end
		for _, seam in plan.seams do
			for k = 2, #seam do
				local a, b =
					v(seam[k - 1].x, seam[k - 1].y, seam[k - 1].z),
					v(seam[k].x, seam[k].y, seam[k].z)
				local plank = rbx.Instance.new("Part")
				plank.Name, plank.Anchored, plank.Material = "Seam", true, rbx.Enum.Material.Neon
				plank.Size = v(8, 1, (b - a).Magnitude + 6) -- overlapping, so corners have no gaps
				plank.CFrame = rbx.CFrame.lookAt((a + b) / 2, b) * rbx.CFrame.new(0, -0.5, 0)
				plank.Color, plank.Parent = rgb(Patchwork.SEAM[k % 2 + 1]), sky
			end
		end
		for _, chunk in plan.chunks do
			local into, look = model("PatchworkChunk", sky), chunk.look
			into:SetAttribute("kind", look.kind)
			local at = cf(chunk.at.x, chunk.at.y - 3, chunk.at.z) -- `at` is the patches' top
			for gx = -1, 1 do
				for gz = -1, 1 do
					local c, there = look.colours[(gx + gz) % 2 + 1], at * cf(gx * 12, 0, gz * 12)
					block(into, "Patch", v(12, 6, 12), there, c, M[look.material])
				end
			end
			block(into, "Rock", v(28, 10, 28), at * cf(0, -8, 0), { 110, 90, 120 }, M.Slate)
			block(into, "Beacon", v(2, 18, 2), at * cf(0, 12, 0), Patchwork.SEAM[1], M.Neon).CanCollide =
				false
		end
		-- The Iron Sovereign's fortress: a riveted deck (its top at y + 2, clear for the raid) on
		-- a rusted keel, walls and turrets, and behind it a keep crowned by a saucepan.
		local keep, f = model("SovereignFortress", sky), plan.fortress
		local at, plate, iron, rust =
			cf(f.x, f.y - 2, f.z), { 150, 155, 165 }, { 75, 78, 88 }, { 120, 95, 80 }
		block(keep, "Deck", v(110, 8, 110), at, plate, M.DiamondPlate)
		block(keep, "Keel", v(80, 20, 80), at * cf(0, -14, 0), rust, M.CorrodedMetal)
		block(keep, "Keel", v(44, 18, 44), at * cf(0, -32, 0), rust, M.CorrodedMetal)
		for side = 0, 3 do
			local turn = at * rbx.CFrame.Angles(0, side * math.pi / 2, 0)
			block(keep, "Wall", v(110, 14, 3), turn * cf(0, 11, 53.5), iron, M.CorrodedMetal)
			block(keep, "Turret", v(12, 30, 12), turn * cf(52, 19, 52), plate, M.DiamondPlate)
		end
		local back = at * cf(0, 0, -75) -- the keep's own annex, off the raid's deck
		block(keep, "Annex", v(40, 8, 40), back, plate, M.DiamondPlate)
		local up = rbx.CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X: stand it up
		local pieces: { { any } } = {
			{ "Keep", v(44, 24, 24), 26, iron, M.CorrodedMetal },
			{ "Band", v(3, 26, 26), 44, { 120, 50, 190 }, M.Neon },
			{ "Saucepan", v(14, 40, 40), 55, plate, M.DiamondPlate },
			{ "Rim", v(2, 43, 43), 62, plate, M.DiamondPlate },
		}
		for _, piece in pieces do
			local there = back * cf(0, piece[3], 0) * up
			block(keep, piece[1], piece[2], there, piece[4], piece[5]).Shape =
				rbx.Enum.PartType.Cylinder
		end
		block(keep, "Handle", v(36, 3, 6), back * cf(38, 58, 0), iron, M.CorrodedMetal)
		block(keep, "HandleEnd", v(6, 6, 6), back * cf(56, 58, 0), iron, M.CorrodedMetal).Shape =
			rbx.Enum.PartType.Ball
		local top = at * cf(0, 4, 0) -- the deck's top: RaidWorld.site centres the raid here
		RaidWorld.grow(keep, top, f.scale or 1) -- the raid's 198-stud deck (#1756)
		keep.WorldPivot = top
		keep.ModelStreamingMode = rbx.Enum.ModelStreamingMode.Persistent -- seen from anywhere
		sky.Parent = parent
		-- The storm: the Lighting's own Atmosphere (or one made for the event) and a grade.
		local atmosphere = lighting:FindFirstChildWhichIsA("Atmosphere")
		if not atmosphere then
			atmosphere = rbx.Instance.new("Atmosphere")
			atmosphere.Parent = sky -- moved into Lighting below, and gone with the folder
		end
		local look = Patchwork.SKY
		grade.TintColor, grade.Contrast, grade.Saturation =
			rgb(look.grade.tint), look.grade.Contrast, look.grade.Saturation
		local storm = table.clone(look.atmosphere) :: { [string]: any }
		storm.Color, storm.Decay, storm.Parent = rgb(look.haze), rgb(look.horizon), lighting
		for _, swap in
			{ { lighting, look.lighting }, { atmosphere, storm }, { grade, { Parent = lighting } } }
		do
			local props = {}
			for prop in swap[2] do
				table.insert(props, prop)
			end
			table.insert(undos, Patchwork.save({ swap[1] }, props))
			for prop, value in swap[2] do
				swap[1][prop] = value
			end
		end
	end
	-- A build that fails partway puts back what it moved, so the next check starts clean.
	local failure = nil
	xpcall(build, function(err)
		failure = err
	end)
	if failure then
		undo()
		error(failure, 0)
	end
	return undo
end

-- An island's ground probe in play: a ray straight down through `height` that sees only the
-- island's own solid parts, so its trees and props count but invisible weather volumes don't.
-- `world` is the Workspace.
function Patchwork.raycaster(rbx: any, world: any): (any, number) -> (number, number) -> number?
	return function(island: any, height: number)
		local params = rbx.RaycastParams.new()
		params.FilterType, params.RespectCanCollide = rbx.Enum.RaycastFilterType.Include, true
		params.FilterDescendantsInstances = { island }
		local down = rbx.Vector3.new(0, -Patchwork.PROBE * 2, 0)
		return function(x: number, z: number): number?
			local hit = world:Raycast(rbx.Vector3.new(x, height + Patchwork.PROBE, z), down, params)
			return hit and hit.Position.Y
		end
	end
end

-- Players ride the quilt: whoever stands on a moving island as the world fuses or comes apart
-- moves with it, and whoever stands on the storm's own ground (`sky`: a bridge, seam or echo)
-- as it comes apart lands at `home`. `under(character)` is the part beneath their feet (a
-- raycast in play), read before the move; the returned `carry(rbx, sign, home)` runs after it,
-- sign 1 carrying riders out with their islands and -1 back.
function Patchwork.riders(
	plan: any,
	models: any,
	characters: { any },
	under: (any) -> any?,
	sky: any?
)
	local riding = {}
	for _, character in characters do
		local ground, shift = under(character), nil
		for name, move in plan.islands do
			local island = models[name] and models[name][1]
			if ground and island and ground:IsDescendantOf(island) then
				shift = move.shift
			end
		end
		if shift or (ground and sky and ground:IsDescendantOf(sky)) then
			table.insert(riding, { character = character, shift = shift })
		end
	end
	return function(rbx: any, sign: number, home: any?)
		for _, rider in riding do
			local s, at = rider.shift, rider.character:GetPivot()
			local to = if s then at + rbx.Vector3.new(s.x, s.y, s.z) * sign else home
			if to then
				rider.character:PivotTo(to)
			end
		end
	end
end

-- Server wiring: re-checks the event every CHECK seconds against this place's id. `progress`
-- (player, kind) feeds the questline's glideChunk and beacons steps (PatchworkFlight).
function Patchwork.start(
	config: any,
	Rules: any,
	rbx: any,
	skip: any?,
	arcade: any?,
	progress: ((Player, string) -> ())?
)
	local models, aside, home = {}, {}, nil
	local function under(character: any): any? -- the part beneath a player's feet
		local root, params = character:FindFirstChild("HumanoidRootPart"), RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances =
			Enum.RaycastFilterType.Exclude, { character }
		local hit = root
			and workspace:Raycast(root.Position, Vector3.new(0, -Patchwork.FEET, 0), params)
		return hit and hit.Instance
	end
	local function characters(): { any }
		local found = {}
		for _, player in game:GetService("Players"):GetPlayers() do
			if player.Character then
				table.insert(found, player.Character)
			end
		end
		return found
	end
	local watch = Patchwork.watch(config, Rules, game.PlaceId, {
		nodes = function()
			local nodes
			local tags = game:GetService("CollectionService")
			nodes, models, aside =
				Patchwork.find(tags, rbx, skip, arcade, Patchwork.raycaster(rbx, workspace))
			for _, node in nodes do -- the hub's spawns: where the stranded land as it comes apart
				if not home and not node.fixed then
					home = CFrame.new(node.at.x, node.at.y + 5, node.at.z)
				end
			end
			return nodes
		end,
		apply = function(plan)
			local out = Patchwork.riders(plan, models, characters(), under)
			local undo =
				Patchwork.apply(plan, models, rbx, game:GetService("Lighting"), workspace, aside)
			out(rbx, 1)
			return function()
				local sky = workspace:FindFirstChild("PatchworkSky")
				local back = Patchwork.riders(plan, models, characters(), under, sky)
				undo()
				back(rbx, -1, home)
			end
		end,
	})
	if progress then
		PatchworkFlight.wire(watch, function()
			return models
		end, progress)
	end
	task.spawn(function()
		while true do
			xpcall(watch.tick, function(err)
				warn("Patchwork Sky:", err)
			end, os.time())
			task.wait(Patchwork.CHECK)
		end
	end)
end

return Patchwork
