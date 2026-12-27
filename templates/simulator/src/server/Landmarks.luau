--!strict
-- Landmarks (#1168): where an island's windmills and kite-shop stalls stand. Each piece goes on
-- open grass in the island's outer band, clear of the scenery already standing there, of the
-- other pieces and of the headings bridges take, so the hub reads as a scattered village and
-- every other island gets a windmill to spot it by. Pure and seeded; specced with Lune.
-- IslandDress hands it the island's discs and their reach (it requires this module).

local Landmarks = {}

Landmarks.HUB = { "Windmill", "Stall", "Windmill", "Stall", "Windmill", "Stall" }
Landmarks.ISLAND = { "Windmill" }
Landmarks.CLEAR = { Windmill = 16, Stall = 14 } -- studs of open grass round each kind
Landmarks.APART = 60 -- studs between any two pieces
Landmarks.BAND = { 0.55, 0.85 } -- how far out, as a share of the rim's reach
Landmarks.TRIES = 60 -- candidate spots per piece before it is left out
Landmarks.BIG = 150 -- studs: wider than this is ground (discs, rings), not standing scenery
Landmarks.LANE = 12 -- degrees kept open either side of a bridge's heading (its walk inland)

export type Disc = { x: number, z: number, top: number, radius: number } -- IslandDress.Disc
export type Box = { x: number, z: number, ex: number, ez: number } -- centre and half extents
export type Piece = { kind: string, x: number, y: number, z: number, angle: number }

-- The standing scenery on an island as flat boxes: every part whose top rises above the grass,
-- from 3 studs across (tufts and flowers don't count) up to BIG.
function Landmarks.blocked(island: any, top: number): { Box }
	local boxes = {}
	for _, part in island:GetDescendants() do
		if part:IsA("BasePart") then
			local cf, half = part.CFrame, part.Size / 2
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local function extent(axis: string): number
				return math.abs(r[axis]) * half.X
					+ math.abs(u[axis]) * half.Y
					+ math.abs(l[axis]) * half.Z
			end
			local ex, ey, ez = extent("X"), extent("Y"), extent("Z")
			local wide = math.max(ex, ez) * 2
			if cf.Position.Y + ey > top + 0.05 and wide >= 3 and wide < Landmarks.BIG then
				table.insert(boxes, { x = cf.Position.X, z = cf.Position.Z, ex = ex, ez = ez })
			end
		end
	end
	return boxes
end

-- The pieces for one island, `kinds` in order; a piece with no free spot is left out. `reach`
-- is how far the grass reaches along an angle (IslandDress.reach).
function Landmarks.plan(
	discs: { Disc },
	reach: ({ Disc }, number) -> number,
	blocked: { Box },
	others: { { x: number, z: number } },
	random: () -> number,
	kinds: { string }
): { Piece }
	local c, top = discs[1], -math.huge
	for _, d in discs do
		top = math.max(top, d.top)
	end
	local pieces: { Piece } = {}
	local function free(kind: string, x: number, z: number, angle: number): boolean
		for _, o in others do
			local off = math.atan2(o.z - c.z, o.x - c.x) - angle
			if math.abs((off + math.pi) % (2 * math.pi) - math.pi) <= math.rad(Landmarks.LANE) then
				return false
			end
		end
		local clear = Landmarks.CLEAR[kind]
		for _, b in blocked do
			if math.abs(x - b.x) < b.ex + clear and math.abs(z - b.z) < b.ez + clear then
				return false
			end
		end
		for _, p in pieces do
			if (p.x - x) ^ 2 + (p.z - z) ^ 2 < Landmarks.APART ^ 2 then
				return false
			end
		end
		return true
	end
	for _, kind in kinds do
		for _ = 1, Landmarks.TRIES do
			local angle = random() * 2 * math.pi
			local share = Landmarks.BAND[1] + (Landmarks.BAND[2] - Landmarks.BAND[1]) * random()
			local r = reach(discs, angle) * share
			local x, z = c.x + math.cos(angle) * r, c.z + math.sin(angle) * r
			if free(kind, x, z, angle) then
				table.insert(pieces, { kind = kind, x = x, y = top, z = z, angle = angle })
				break
			end
		end
	end
	return pieces
end

return Landmarks
