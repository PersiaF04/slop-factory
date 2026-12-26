--!strict
-- The Patchwork Sky (#981): while the event is on, the server tilts the hand-built islands
-- loose and stitches them into a war-world, then puts every part back. `plan` is pure (Lune
-- specs); `nodes` are the islands in zone order with the point each tilts about (`fixed` ones,
-- like the arcade plaza, are stitched in but never moved).
local Patchwork = {}

Patchwork.CHECK = 30 -- seconds between event checks
Patchwork.TILT = 10 -- degrees at most, about each flat axis
Patchwork.LIFT = 20 -- studs up or down at most
Patchwork.SEGMENTS = 12 -- zigzag planks per seam
Patchwork.ZIG = 18 -- how far each zigzag corner swings off the straight line
Patchwork.FORTRESS = { x = 0, y = 260, z = 300 } -- the Iron Sovereign's keep, over the hub
-- Floating chunks of mismatched worlds, each a 3x3 quilt of two-tone patches with a Beacon.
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

export type Point = { x: number, y: number, z: number }
export type Node = { name: string, at: Point, fixed: boolean? }

-- A deterministic number in [0, 1) for a seed and a key (xorshift over the bytes).
local function unit(seed: string, key: string): number
	local h, text = 2463534242, seed .. "/" .. key
	for i = 1, #text + 8 do -- 8 more rounds, so the last bytes reach every bit
		h = bit32.bxor(h, string.byte(text, i) or 0)
		h = bit32.bxor(h, bit32.lshift(h, 13))
		h = bit32.bxor(h, bit32.rshift(h, 17))
		h = bit32.bxor(h, bit32.lshift(h, 5))
	end
	return h / 4294967296
end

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

-- The transformation while the event is on, or nil: no event block, outside the window, or
-- no hand-built islands. Seeded from the event id, so every server builds the same world.
function Patchwork.plan(
	config: any,
	Rules: any,
	now: number,
	placeId: number?,
	nodes: { Node }
): any?
	if not config.event or not (Rules.event(config, now, placeId)) or #nodes == 0 then
		return nil
	end
	local seed = tostring(config.event.id or config.event.currency)
	local islands, lifts, seams = {}, {}, {}
	for i, node in nodes do
		lifts[i] = 0
		if not node.fixed then
			local function spread(key: string, most: number): number
				return (unit(seed, node.name .. key) * 2 - 1) * most
			end
			lifts[i] = spread("y", Patchwork.LIFT)
			islands[node.name] = {
				at = node.at,
				lift = lifts[i],
				tilt = { x = spread("rx", Patchwork.TILT), z = spread("rz", Patchwork.TILT) },
			}
		end
	end
	-- Each island tilts about its anchor, so a seam's ends move by the lift alone.
	local function lifted(i: number): Point
		return { x = nodes[i].at.x, y = nodes[i].at.y + lifts[i], z = nodes[i].at.z }
	end
	for i = 1, #nodes - 1 do
		table.insert(seams, Patchwork.zigzag(lifted(i), lifted(i + 1)))
	end
	-- The chunks sit on alternate corners of the first seam between two islands, so the
	-- stitches walk through them and a glide can hop from one to the next.
	local chunks = {}
	for i = 1, #nodes - 1 do
		if #chunks == 0 and not nodes[i].fixed and not nodes[i + 1].fixed then
			for c, look in Patchwork.CHUNKS do
				table.insert(chunks, { look = look, at = seams[i][1 + 2 * c] })
			end
		end
	end
	return { islands = islands, seams = seams, chunks = chunks, fortress = Patchwork.FORTRESS }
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

-- The storm while the event is on: dusk light, a purple haze with a green horizon, a grade.
Patchwork.SKY = {
	lighting = { ClockTime = 19.5, Brightness = 1.6 },
	atmosphere = { Density = 0.45, Haze = 3, Glare = 0.4 },
	haze = { 150, 90, 205 },
	horizon = { 80, 210, 120 },
	tint = { 225, 205, 255 },
}
Patchwork.SEAM = { { 120, 255, 140 }, { 190, 90, 255 } } -- neon stitches, alternating

-- The hand-built map's islands as plan nodes, from its tags: the hub is the Model holding the
-- Spawn parts, anchored at their middle; zone k is the hub's sibling Model nearest its
-- ZoneSpawn (`zone` attribute k), anchored where that bridge lands. Parts under `skip` (the
-- template's own world) don't count; `arcade` (the plaza's top) is stitched in first.
function Patchwork.find(tags: any, skip: any?, arcade: any?): ({ Node }, { [string]: any })
	local function tagged(tag: string): { any }
		local found = {}
		for _, item in tags:GetTagged(tag) do
			if item:IsA("BasePart") and not (skip and item:IsDescendantOf(skip)) then
				table.insert(found, item)
			end
		end
		return found
	end
	local nodes, models = {}, {}
	local function add(name: string, at: any, model: any?) -- no model: fixed
		models[name] = model
		table.insert(
			nodes,
			{ name = name, at = { x = at.X, y = at.Y, z = at.Z }, fixed = not model }
		)
	end
	local spawns = tagged("Spawn")
	local hub = spawns[1] and spawns[1]:FindFirstAncestorWhichIsA("Model")
	if not hub or not hub.Parent then
		return {}, {}
	end
	if arcade then
		add("Arcade", arcade)
	end
	local sum = Vector3.zero
	for _, spawn in spawns do
		sum += spawn.Position + spawn.Size * Vector3.yAxis / 2
	end
	add(hub.Name, sum / #spawns, hub)
	local pads = tagged("ZoneSpawn")
	table.sort(pads, function(a, b)
		return (a:GetAttribute("zone") or 0) < (b:GetAttribute("zone") or 0)
	end)
	for _, pad in pads do
		local best, far = nil, math.huge
		for _, island in hub.Parent:GetChildren() do
			local d = island:IsA("Model") and (island:GetPivot().Position - pad.Position).Magnitude
			if d and d < far and not models[island.Name] then
				best, far = island, d
			end
		end
		if best then
			add(best.Name, pad.Position + pad.Size * Vector3.yAxis / 2, best)
		end
	end
	return nodes, models
end

-- Builds a plan into the world and returns its exact undo. Island parts are anchored, so each
-- one turns about its island's anchor. `rbx` holds the engine types (@lune/roblox in specs).
function Patchwork.apply(
	plan: any,
	models: { [string]: any },
	rbx: any,
	lighting: any,
	parent: any
): () -> ()
	local v, undos = rbx.Vector3.new, {}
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
	for name, move in plan.islands do
		local parts = {}
		for _, part in models[name]:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
		table.insert(undos, Patchwork.save(parts, { "CFrame" }))
		local at = v(move.at.x, move.at.y, move.at.z)
		local turn = rbx.CFrame.new(at + v(0, move.lift, 0))
			* rbx.CFrame.Angles(math.rad(move.tilt.x), 0, math.rad(move.tilt.z))
			* rbx.CFrame.new(-at)
		for _, part in parts do
			part.CFrame = turn * part.CFrame
		end
	end
	local sky = rbx.Instance.new("Folder")
	sky.Name = "PatchworkSky"
	for _, seam in plan.seams do
		for k = 2, #seam do
			local a, b =
				v(seam[k - 1].x, seam[k - 1].y, seam[k - 1].z), v(seam[k].x, seam[k].y, seam[k].z)
			local at = rbx.CFrame.lookAt((a + b) / 2, b) * cf(0, -0.5, 0)
			-- Overlapping planks, so the zigzag's corners have no gaps.
			block(
				sky,
				"Seam",
				v(8, 1, (b - a).Magnitude + 6),
				at,
				Patchwork.SEAM[k % 2 + 1],
				M.Neon
			)
		end
	end
	for _, chunk in plan.chunks do
		local into, look = model("PatchworkChunk", sky), chunk.look
		into:SetAttribute("kind", look.kind)
		local at = cf(chunk.at.x, chunk.at.y - 3, chunk.at.z) -- patch tops level with the seam
		for gx = -1, 1 do
			for gz = -1, 1 do
				local c = look.colours[(gx + gz) % 2 + 1]
				block(
					into,
					"Patch",
					v(12, 6, 12),
					at * cf(gx * 12, 0, gz * 12),
					c,
					M[look.material]
				)
			end
		end
		block(into, "Rock", v(28, 10, 28), at * cf(0, -8, 0), { 110, 90, 120 }, M.Slate)
		block(into, "Beacon", v(2, 18, 2), at * cf(0, 12, 0), Patchwork.SEAM[1], M.Neon).CanCollide =
			false
	end
	-- The Iron Sovereign's fortress: a riveted deck on a rusted keel, walls and turrets, and a
	-- round keep crowned by a saucepan, handle and all.
	local keep, f = model("SovereignFortress", sky), plan.fortress
	local at, plate, iron = cf(f.x, f.y, f.z), { 150, 155, 165 }, { 75, 78, 88 }
	block(keep, "Deck", v(110, 8, 110), at, plate, M.DiamondPlate)
	block(keep, "Keel", v(80, 20, 80), at * cf(0, -14, 0), { 120, 95, 80 }, M.CorrodedMetal)
	block(keep, "Keel", v(44, 18, 44), at * cf(0, -32, 0), { 120, 95, 80 }, M.CorrodedMetal)
	for side = 0, 3 do
		local turn = at * rbx.CFrame.Angles(0, side * math.pi / 2, 0)
		block(keep, "Wall", v(110, 14, 3), turn * cf(0, 11, 53.5), iron, M.CorrodedMetal)
		block(keep, "Turret", v(12, 30, 12), turn * cf(52, 19, 52), plate, M.DiamondPlate)
	end
	local up = rbx.CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X: stand it up
	local pieces: { { any } } = {
		{ "Keep", v(44, 24, 24), 26, iron, M.CorrodedMetal },
		{ "Band", v(3, 26, 26), 44, { 120, 50, 190 }, M.Neon },
		{ "Saucepan", v(14, 40, 40), 55, plate, M.DiamondPlate },
		{ "Rim", v(2, 43, 43), 62, plate, M.DiamondPlate },
	}
	for _, piece in pieces do
		local part =
			block(keep, piece[1], piece[2], at * cf(0, piece[3], 0) * up, piece[4], piece[5])
		part.Shape = rbx.Enum.PartType.Cylinder
	end
	block(keep, "Handle", v(36, 3, 6), at * cf(38, 58, 0), iron, M.CorrodedMetal)
	block(keep, "HandleEnd", v(6, 6, 6), at * cf(56, 58, 0), iron, M.CorrodedMetal).Shape =
		rbx.Enum.PartType.Ball
	keep.WorldPivot = at * cf(0, 4, 0) -- the deck's top: the raid (RaidWorld.site) centres here
	sky.Parent = parent
	-- The storm: the Lighting's own Atmosphere (or one made for the event) and a grade.
	local atmosphere = lighting:FindFirstChildWhichIsA("Atmosphere")
	if not atmosphere then
		atmosphere = rbx.Instance.new("Atmosphere")
		atmosphere.Parent = sky -- moved into Lighting below, and gone with the folder
	end
	local grade = rbx.Instance.new("ColorCorrectionEffect")
	grade.Name, grade.TintColor, grade.Contrast, grade.Saturation =
		"PatchworkGrade", rgb(Patchwork.SKY.tint), 0.2, 0.25
	local storm = table.clone(Patchwork.SKY.atmosphere) :: { [string]: any }
	storm.Color, storm.Decay = rgb(Patchwork.SKY.haze), rgb(Patchwork.SKY.horizon)
	storm.Parent = lighting
	for _, look in
		{
			{ lighting, Patchwork.SKY.lighting },
			{ atmosphere, storm },
			{ grade, { Parent = lighting } },
		}
	do
		local props = {}
		for prop in look[2] do
			table.insert(props, prop)
		end
		table.insert(undos, Patchwork.save({ look[1] }, props))
		for prop, value in look[2] do
			look[1][prop] = value
		end
	end
	return function()
		for i = #undos, 1, -1 do
			undos[i]()
		end
		grade:Destroy()
		sky:Destroy()
	end
end

-- Server wiring: re-checks the event every CHECK seconds against this place's id.
function Patchwork.start(config: any, Rules: any, rbx: any, skip: any?, arcade: any?)
	local models = {}
	local watch = Patchwork.watch(config, Rules, game.PlaceId, {
		nodes = function()
			local nodes
			nodes, models = Patchwork.find(game:GetService("CollectionService"), skip, arcade)
			return nodes
		end,
		apply = function(plan)
			return Patchwork.apply(plan, models, rbx, game:GetService("Lighting"), workspace)
		end,
	})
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
