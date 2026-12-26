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
Patchwork.SLOPE = 30 -- degrees: the steepest plank a seam may have, or it isn't laid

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
		local seam = Patchwork.zigzag(lifted(i), lifted(i + 1))
		if Patchwork.walkable(seam) then -- a pair stacked too steeply gets no seam
			table.insert(seams, seam)
		end
	end
	return { islands = islands, seams = seams }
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
	grade = { tint = { 225, 205, 255 }, Contrast = 0.2, Saturation = 0.25 },
}
Patchwork.SEAM = { { 120, 255, 140 }, { 190, 90, 255 } } -- neon stitches, alternating

-- The hand-built map's islands as plan nodes, from its tags: the hub is the Model holding the
-- Spawn parts, anchored at their middle; zone k is the hub's sibling Model nearest its
-- ZoneSpawn (`zone` attribute k), anchored where that bridge lands; the ZoneSpawn moves with
-- it, so Go still lands on the ground. Parts under `skip` (the template's own world) don't
-- count; `arcade` (the plaza's top) is stitched in first. `models` maps a name to what moves.
function Patchwork.find(
	tags: any,
	rbx: any,
	skip: any?,
	arcade: any?
): ({ Node }, { [string]: { any } })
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
		if moves then
			models[name] = moves
		end
		table.insert(
			nodes,
			{ name = name, at = { x = at.X, y = at.Y, z = at.Z }, fixed = not moves }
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
	return nodes, models
end

-- Builds a plan into the world and returns its exact undo. Island parts are anchored, so each
-- one turns about its island's anchor. `rbx` holds the engine types (@lune/roblox in specs).
function Patchwork.apply(
	plan: any,
	models: { [string]: { any } },
	rbx: any,
	lighting: any,
	parent: any
): () -> ()
	local v, undos, sky = rbx.Vector3.new, {}, rbx.Instance.new("Folder")
	local grade = rbx.Instance.new("ColorCorrectionEffect")
	sky.Name, grade.Name = "PatchworkSky", "PatchworkGrade"
	local function rgb(c: { number }): any
		return rbx.Color3.fromRGB(c[1], c[2], c[3])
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
			local parts = {}
			for _, root in models[name] do
				local all = root:GetDescendants()
				table.insert(all, root)
				for _, part in all do
					if part:IsA("BasePart") then
						table.insert(parts, part)
					end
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

-- Server wiring: re-checks the event every CHECK seconds against this place's id.
function Patchwork.start(config: any, Rules: any, rbx: any, skip: any?, arcade: any?)
	local models = {}
	local watch = Patchwork.watch(config, Rules, game.PlaceId, {
		nodes = function()
			local nodes
			nodes, models = Patchwork.find(game:GetService("CollectionService"), rbx, skip, arcade)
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
