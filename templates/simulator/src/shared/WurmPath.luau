--!strict
-- The Mega-Wurm's path (#1017, #1164): it dives through the breach pit's bowl. Each DIVE seconds
-- it lies UNDER the sand at a new spot while a ripple there telegraphs it, then breaches, arcs
-- PEAK studs over the sand with four glowing rings orbiting its head, and burrows halfway to its
-- next spot. A pure function of the eruption's seed and the server clock
-- (workspace:GetServerTimeNow()), so the server checks ring passes and every client draws the
-- same Wurm with no per-frame replication. Points are { X, Y, Z } tables.
local WurmPath = {}

WurmPath.CENTRE = { 0, 750 } -- the dune place's breach pit (DuneWorld.REGIONS.breachPit)
WurmPath.PIT = { radius = 140, up = 60 } -- its bowl: a sphere's cap carved from the sand
WurmPath.DIVE, WurmPath.UNDER = 18, 5 -- seconds a surfacing takes; the first UNDER, it lurks
WurmPath.PEAK, WurmPath.DEPTH = 70, 30 -- studs over the sand at the arc's top; under it, hidden
WurmPath.SPOTS = { 40, 105 } -- studs out from CENTRE a breach can be, inside the bowl's rim
WurmPath.RING_ORBIT, WurmPath.RING_SPIN = 12, 1.6 -- ring distance from the head, radians/s
WurmPath.SEGMENT = 0.6 -- seconds of path between body segments (about 8 studs)
WurmPath.SEGMENTS = 14

-- The ground's height at (x, z): the pit's bowl, else the sand at y = 0.
function WurmPath.floor(x: number, z: number): number
	local p, pit = WurmPath.CENTRE, WurmPath.PIT
	local d2 = (x - p[1]) ^ 2 + (z - p[2]) ^ 2
	return if d2 < pit.radius ^ 2 - pit.up ^ 2 then pit.up - math.sqrt(pit.radius ^ 2 - d2) else 0
end

-- Surfacing `n`'s breach spot { X, Z }: a golden-angle step round the pit, its distance out
-- from the centre varying within SPOTS; a different walk each eruption (`seed`).
function WurmPath.spot(seed: number, n: number): any
	local a = (seed * 2.39996 + n * 2.39996) % (2 * math.pi)
	local f = (n * 0.618034 + seed * 0.31) % 1
	local r = WurmPath.SPOTS[1] + (WurmPath.SPOTS[2] - WurmPath.SPOTS[1]) * f
	return { X = WurmPath.CENTRE[1] + math.cos(a) * r, Z = WurmPath.CENTRE[2] + math.sin(a) * r }
end

-- The arc's fraction at which the head breaks the sand (its rise reaches DEPTH).
local BREAK = math.asin(WurmPath.DEPTH / (WurmPath.PEAK + WurmPath.DEPTH)) / math.pi

-- The telegraph: until the head breaks the sand, { X, Y (the sand), Z, t (0..1 to the breach) }
-- over it, where it will break through; nil while it's out.
function WurmPath.ripple(seed: number, now: number): any?
	local n = now // WurmPath.DIVE
	local into = now - n * WurmPath.DIVE
	local breach = WurmPath.UNDER + BREAK * (WurmPath.DIVE - WurmPath.UNDER)
	if into >= breach then
		return nil
	end
	local head = WurmPath.head(seed, now)
	return { X = head.X, Y = WurmPath.floor(head.X, head.Z), Z = head.Z, t = into / breach }
end

-- The head at `now` for the eruption with `seed` (its window index).
function WurmPath.head(seed: number, now: number): any
	local n = now // WurmPath.DIVE
	local into, a = now - n * WurmPath.DIVE, WurmPath.spot(seed, n)
	if into < WurmPath.UNDER then
		return { X = a.X, Y = WurmPath.floor(a.X, a.Z) - WurmPath.DEPTH, Z = a.Z }
	end
	local nextSpot = WurmPath.spot(seed, n + 1)
	local s = (into - WurmPath.UNDER) / (WurmPath.DIVE - WurmPath.UNDER) -- 0..1 along the arc
	local x = a.X + (nextSpot.X - a.X) * s / 2 -- it burrows halfway to the next spot
	local z = a.Z + (nextSpot.Z - a.Z) * s / 2
	local rise = (WurmPath.PEAK + WurmPath.DEPTH) * math.sin(math.pi * s)
	return { X = x, Y = WurmPath.floor(x, z) - WurmPath.DEPTH + rise, Z = z }
end

-- Body segment `i` (1 = behind the head) trails along the same path.
function WurmPath.segment(seed: number, now: number, i: number): any
	return WurmPath.head(seed, now - i * WurmPath.SEGMENT)
end

-- Ring `i` of 4: orbiting the head in its vertical plane, a quarter turn apart.
function WurmPath.ring(seed: number, now: number, i: number): any
	local head = WurmPath.head(seed, now)
	local a = now * WurmPath.RING_SPIN + (i - 1) * math.pi / 2
	local ahead = WurmPath.head(seed, now + 0.1)
	local around = math.atan2(ahead.Z - head.Z, ahead.X - head.X) + math.pi / 2 -- across its way
	local out = math.cos(a) * WurmPath.RING_ORBIT
	return {
		X = head.X + math.cos(around) * out,
		Y = head.Y + math.sin(a) * WurmPath.RING_ORBIT,
		Z = head.Z + math.sin(around) * out,
	}
end

function WurmPath.distance(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2)
end

return WurmPath
