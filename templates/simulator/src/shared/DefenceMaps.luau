--!strict
-- Critter Defence goes big (#1893): the v2 board contract. Each map is 320 x 260 board studs
-- (x east, z south, origin at the centre) with routes the drones walk, ledges that lift a
-- tower for range, blocked ground (ravines, the Seam, the Anchor) and tunnels where the path
-- runs under a ledge. Towers go anywhere on the GRID that clears the path, blocked ground and
-- other towers. Pure: DefenceRun (server), the placement ghost (client) and specs share it.
local DefenceMaps = {}

DefenceMaps.SIZE = { x = 320, z = 260 }
DefenceMaps.GRID = 4 -- placement snaps to this many studs
DefenceMaps.PATH_WIDTH = 10 -- the channel the drones walk
DefenceMaps.FOOT = 6 -- a tower's square footprint
DefenceMaps.HIGH_GROUND = 0.2 -- range bonus on any ledge
DefenceMaps.MARGIN = 6 -- studs kept clear of the board's edge

export type Ledge = { x1: number, z1: number, x2: number, z2: number, h: number }
export type Map = {
	id: string,
	name: string,
	routes: { [string]: { { number } } }, -- each a polyline { x, z } from the Seam to the Anchor
	branchFrom: number, -- wave the branch route opens (Defence.BRANCH_WAVE's role)
	ledges: { Ledge },
	blocked: { { number } }, -- { x1, z1, x2, z2 } rects nothing is built on
	tunnels: { { number } }, -- { x1, z1, x2, z2 }: path inside is covered (towers above may build)
}

-- stylua: ignore start
local MEADOW: Map = {
	id = "meadow", name = "Meadow Quilt", branchFrom = 6,
	routes = {
		main = { { -150, -110 }, { 120, -110 }, { 120, -70 }, { -120, -70 }, { -120, -10 },
			{ -30, -10 }, { 30, -10 }, { 40, -10 }, { 40, 50 }, { -80, 50 }, { -80, 100 }, { 140, 100 } },
		branch = { { -150, -110 }, { -150, -10 }, { -120, -10 }, { -30, -10 }, { 30, -10 }, { 40, -10 }, { 40, 50 },
			{ -80, 50 }, { -80, 100 }, { 140, 100 } },
	},
	ledges = {
		{ x1 = -30, z1 = -40, x2 = 30, z2 = 20, h = 12 }, -- the central hill (the tunnel runs under)
		{ x1 = -60, z1 = -100, x2 = -10, z2 = -80, h = 6 }, -- between the first two legs
		{ x1 = 70, z1 = 10, x2 = 110, z2 = 40, h = 8 },
		{ x1 = -150, z1 = 62, x2 = -100, z2 = 90, h = 6 },
	},
	blocked = {
		{ 55, 60, 85, 130 }, -- the ravine (the path bridges it at z 100)
		{ 120, 80, 160, 120 }, -- the Kite Anchor
		{ -160, -130, -135, -95 }, -- the Torn Seam
	},
	tunnels = { { -30, -16, 30, -4 } },
}
-- stylua: ignore end

DefenceMaps.MAPS = { meadow = MEADOW } :: { [string]: Map }
DefenceMaps.ORDER = { "meadow" }

local function inside(r: { number }, x: number, z: number): boolean
	return x >= r[1] and x <= r[3] and z >= r[2] and z <= r[4]
end

-- The nearest grid point to a board position.
function DefenceMaps.snap(v: number): number
	return math.floor(v / DefenceMaps.GRID + 0.5) * DefenceMaps.GRID
end

-- The ground's height at a board point: the highest ledge it stands on, else 0.
function DefenceMaps.heightAt(map: Map, x: number, z: number): number
	local h = 0
	for _, l in map.ledges do
		if inside({ l.x1, l.z1, l.x2, l.z2 }, x, z) then
			h = math.max(h, l.h)
		end
	end
	return h
end

-- A tower's range multiplier at that height.
function DefenceMaps.rangeBonus(h: number): number
	return if h > 0 then 1 + DefenceMaps.HIGH_GROUND else 1
end

-- Studs from a point to segment a-b.
local function gap(x: number, z: number, a: { number }, b: { number }): number
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - a[1] - t * dx) ^ 2 + (z - a[2] - t * dz) ^ 2)
end

local function covered(map: Map, x: number, z: number): boolean
	for _, t in map.tunnels do
		if inside(t, x, z) then
			return true
		end
	end
	return false
end

-- Whether a tower fits at (x, z) beside `towers` ({ x, z } each): ok, or false and why
-- ("edge", "blocked", "path", "tower"). A ledge over a tunnel builds over the covered path.
function DefenceMaps.canPlace(
	map: Map,
	x: number,
	z: number,
	towers: { { number } }
): (boolean, string?)
	local f, half = DefenceMaps.FOOT, DefenceMaps.FOOT / 2
	local sx, sz =
		DefenceMaps.SIZE.x / 2 - DefenceMaps.MARGIN, DefenceMaps.SIZE.z / 2 - DefenceMaps.MARGIN
	if math.abs(x) > sx - half or math.abs(z) > sz - half then
		return false, "edge"
	end
	for _, r in map.blocked do
		if x + half > r[1] and x - half < r[3] and z + half > r[2] and z - half < r[4] then
			return false, "blocked"
		end
	end
	local high = DefenceMaps.heightAt(map, x, z) > 0
	for _, route in map.routes do
		for i = 2, #route do
			local a, b = route[i - 1], route[i]
			local mx, mz = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
			local underground = high and covered(map, mx, mz)
			if not underground and gap(x, z, a, b) < DefenceMaps.PATH_WIDTH / 2 + half then
				return false, "path"
			end
		end
	end
	for _, t in towers do
		if math.abs(t[1] - x) < f and math.abs(t[2] - z) < f then
			return false, "tower"
		end
	end
	return true, nil
end

-- The nearest placeable cell to a board point within `reach` studs, walked on GRID —
-- the tutorial's aim resolves "put a critter here" to real grass, never bare path
-- (#1893). Nil when nothing in reach clears canPlace.
function DefenceMaps.nearCell(map: Map, x: number, z: number, reach: number): { number }?
	local best: { number }?, bd = nil, reach * reach
	for dx = -reach, reach, DefenceMaps.GRID do
		for dz = -reach, reach, DefenceMaps.GRID do
			local cx, cz = DefenceMaps.snap(x + dx), DefenceMaps.snap(z + dz)
			local d2 = (cx - x) ^ 2 + (cz - z) ^ 2
			if d2 <= bd and DefenceMaps.canPlace(map, cx, cz, {}) then
				best, bd = { cx, cz }, d2
			end
		end
	end
	return best
end

-- A route's walking length.
function DefenceMaps.length(map: Map, route: string): number
	local r, total = map.routes[route], 0
	for i = 2, #r do
		total += math.sqrt((r[i][1] - r[i - 1][1]) ^ 2 + (r[i][2] - r[i - 1][2]) ^ 2)
	end
	return total
end

-- The point `d` studs along a route (clamped to its ends), whether it's in a tunnel, and its
-- unit heading.
function DefenceMaps.at(
	map: Map,
	route: string,
	d: number
): (number, number, boolean, number, number)
	local r, left = map.routes[route], math.max(0, d)
	for i = 2, #r do
		local a, b = r[i - 1], r[i]
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		local hx, hz = (b[1] - a[1]) / len, (b[2] - a[2]) / len
		if left <= len or i == #r then
			local t = math.min(left, len)
			local x, z = a[1] + hx * t, a[2] + hz * t
			return x, z, covered(map, x, z), hx, hz
		end
		left -= len
	end
	return r[1][1], r[1][2], false, 1, 0
end

return table.freeze(DefenceMaps)
