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

return Patchwork
