--!strict
-- The Critter Defence board (#1611 redesign brief, 12-28): the contract every lane reads.
-- Plateau-local studs: x east, z south, origin at the plateau's centre. The main route runs
-- a long straight, an S-bend whose legs sit 26 apart (one pad covers both), a hairpin round
-- the central hill and the final run to the Anchor; from wave BRANCH_WAVE a second route
-- leaves the Seam down the west edge and rejoins the main route at the hairpin.
local DefenceLayout = {}

DefenceLayout.SIZE = { x = 180, z = 140 } -- the plateau's footprint
DefenceLayout.PATH_WIDTH = 10 -- the sunken channel drones walk
DefenceLayout.PAD_SIZE = 7 -- a build pad's square footprint
DefenceLayout.BRANCH_WAVE = 6
DefenceLayout.HILL = { x = 10, z = -7, radius = 9 } -- the hairpin's centre piece

local MAIN = {
	{ -80, -55 }, -- the Torn Seam
	{ 50, -55 }, -- the long straight
	{ 50, -29 }, -- the S-bend's turn
	{ -50, -29 },
	{ -50, 15 }, -- down the west leg to the hairpin
	{ 30, 15 },
	{ 30, 45 },
	{ 80, 45 }, -- the Kite Anchor
}
local BRANCH = { { -80, -55 }, { -80, 15 }, { -50, 15 } } -- joins MAIN at its 5th point

local function points(list: { { number } }): { { x: number, z: number } }
	local out = {}
	for _, p in list do
		table.insert(out, { x = p[1], z = p[2] })
	end
	return out
end

-- Each route is its full walk from the Seam to the Anchor.
DefenceLayout.ROUTES = {
	main = points(MAIN),
	branch = points({ BRANCH[1], BRANCH[2], BRANCH[3], MAIN[6], MAIN[7], MAIN[8] }),
}

-- Twelve fixed pads: 3 on the straight, 4 in the S-bend, 3 at the hairpin, 2 at the Anchor.
DefenceLayout.PADS = {
	{ id = 1, x = -65, z = -66 },
	{ id = 2, x = -30, z = -66 },
	{ id = 3, x = 5, z = -66 },
	{ id = 4, x = -40, z = -42 },
	{ id = 5, x = -20, z = -42 },
	{ id = 6, x = 15, z = -42 },
	{ id = 7, x = 40, z = -42 },
	{ id = 8, x = -63, z = 0 }, -- covers the west leg and the branch
	{ id = 9, x = -35, z = -7 },
	{ id = 10, x = -15, z = -7 },
	{ id = 11, x = 45, z = 30 },
	{ id = 12, x = 65, z = 58 },
}

-- A route's walking length in studs.
function DefenceLayout.length(route: string): number
	local r, total = DefenceLayout.ROUTES[route], 0
	for i = 2, #r do
		total += math.sqrt((r[i].x - r[i - 1].x) ^ 2 + (r[i].z - r[i - 1].z) ^ 2)
	end
	return total
end

-- The point `d` studs along a route (clamped to its ends) and its unit heading.
function DefenceLayout.at(route: string, d: number): (number, number, number, number)
	local r = DefenceLayout.ROUTES[route]
	local left = math.max(0, d)
	for i = 2, #r do
		local a, b = r[i - 1], r[i]
		local len = math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
		local hx, hz = (b.x - a.x) / len, (b.z - a.z) / len
		if left <= len or i == #r then
			local t = math.min(left, len)
			return a.x + hx * t, a.z + hz * t, hx, hz
		end
		left -= len
	end
	return r[1].x, r[1].z, 1, 0
end

-- The shortest distance from (x, z) to a route's centreline.
function DefenceLayout.gap(route: string, x: number, z: number): number
	local r, best = DefenceLayout.ROUTES[route], math.huge
	for i = 2, #r do
		local a, b = r[i - 1], r[i]
		local dx, dz = b.x - a.x, b.z - a.z
		local t = math.clamp(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, math.sqrt((x - a.x - dx * t) ^ 2 + (z - a.z - dz * t) ^ 2))
	end
	return best
end

return table.freeze(DefenceLayout)
