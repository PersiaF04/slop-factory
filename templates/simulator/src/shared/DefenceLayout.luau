--!strict
-- The Critter Defence board (#1611 redesign brief, 12-28): the contract every lane reads.
-- Plateau-local studs: x east, z south, origin at the plateau's centre. The main route runs
-- a long straight, an S-bend whose legs sit 26 apart (one pad covers both), a hairpin round
-- the central hill and the final run to the Anchor; from wave BRANCH_WAVE a second route
-- leaves the Seam down the west edge and rejoins the main route at the hairpin.
local DefenceMaps = if game
	then require(game:GetService("ReplicatedStorage").Simulator.DefenceMaps)
	else require("./DefenceMaps")

local DefenceLayout = {}

-- The drawn board is the run's map (#1893): the island, its channel and the dressing read
-- these, and DefenceRun marches drones on DefenceMaps' routes, so both come from one table.
-- Before this, the island drew the old 180 x 140 layout while drones walked the 3x Meadow
-- routes off its edges (Persia, 12-29: "the critters arent on path?").
local MAP = DefenceMaps.MAPS.meadow
DefenceLayout.SIZE = DefenceMaps.SIZE -- the plateau's footprint
DefenceLayout.PATH_WIDTH = DefenceMaps.PATH_WIDTH -- the sunken channel drones walk
DefenceLayout.PAD_SIZE = 7 -- a build pad's square footprint
DefenceLayout.BRANCH_WAVE = MAP.branchFrom
DefenceLayout.HILL = { x = 0, z = -28, radius = 9 } -- on the central ledge, north of the tunnel

local function points(list: { { number } }): { { x: number, z: number } }
	local out = {}
	for _, p in list do
		table.insert(out, { x = p[1], z = p[2] })
	end
	return out
end

-- Each route is its full walk from the Seam to the Anchor.
DefenceLayout.ROUTES = {
	main = points(MAP.routes.main),
	branch = points(MAP.routes.branch),
}

-- Twelve legacy pads (the pad tray's spots), each 12 studs off a leg of the path so every
-- tower range (16-30) reaches it; pad 12 sits between the branch and the west leg.
DefenceLayout.PADS = {
	{ id = 1, x = -100, z = -98 },
	{ id = 2, x = -30, z = -98 }, -- on a ledge
	{ id = 3, x = 60, z = -98 },
	{ id = 4, x = 108, z = -90 }, -- the first corner
	{ id = 5, x = -108, z = -40 },
	{ id = 6, x = -45, z = -22 },
	{ id = 7, x = 52, z = 20 },
	{ id = 8, x = 28, z = 62 },
	{ id = 9, x = -68, z = 75 },
	{ id = 10, x = 0, z = 38 },
	{ id = 11, x = 100, z = 88 }, -- the last run to the Anchor
	{ id = 12, x = -135, z = -40 }, -- straddles the branch (x=-150) and the west leg (x=-120)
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
