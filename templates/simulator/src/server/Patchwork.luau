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

return Patchwork
