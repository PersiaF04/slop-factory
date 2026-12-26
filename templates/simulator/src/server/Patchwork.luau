-- The Patchwork Sky (#981): while the event is on, the Iron Sovereign tears up the islands and
-- stitches them into a war-world; when it ends everything goes back. `plan` is pure (Lune
-- specs cover it); `rbx` is Roblox (or Lune's roblox) for the CFrame and Vector3 maths.
local Patchwork = {}

Patchwork.TILT = 10 -- degrees at most...
Patchwork.EDGE = 40 -- ...and never so much that an island's rim moves more than this
Patchwork.LIFT = 20 -- studs up or down
Patchwork.SLOPE = math.rad(25) -- seam ramps stay walkable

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
	local ramps = {}
	for _, island in ordered do
		local move = Patchwork.move(rbx, seed, island)
		local entry = { id = island.id, move = move, from = island.pivot, to = move * island.pivot }
		table.insert(moved, entry)
		byId[island.id] = entry
	end
	for _, e in ends do
		local ramp = byId[e.island] and Patchwork.ramp(rbx, byId[e.island].move, e.at, e.toward)
		if ramp then
			table.insert(ramps, ramp)
		end
	end
	return { islands = moved, ramps = ramps }
end

return Patchwork
