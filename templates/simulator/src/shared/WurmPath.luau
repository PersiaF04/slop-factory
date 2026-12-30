--!strict
-- The Mega-Wurm's path (#1017): a seeded circle round the breach pit, rising and diving in sine
-- waves, with four glowing rings orbiting its head. A pure function of the eruption's seed and
-- the server clock (workspace:GetServerTimeNow()), so the server checks ring passes and every
-- client draws the same Wurm with no per-frame replication. Points are { X, Y, Z } tables.
local WurmPath = {}

WurmPath.CENTRE = { 0, 750 } -- the dune place's breach pit (DuneWorld.REGIONS.breachPit)
WurmPath.PIT = { radius = 140, up = 60 } -- its bowl: a sphere's cap carved from the sand
WurmPath.SPEED = 0.12 -- radians a second around the island
WurmPath.RING_ORBIT, WurmPath.RING_SPIN = 12, 1.6 -- ring distance from the head, radians/s
WurmPath.SEGMENT = 0.6 -- seconds of path between body segments (about 8 studs)
WurmPath.SEGMENTS = 14

-- The ground's height at (x, z): the pit's bowl, else the sand at y = 0.
function WurmPath.floor(x: number, z: number): number
	local p, pit = WurmPath.CENTRE, WurmPath.PIT
	local d2 = (x - p[1]) ^ 2 + (z - p[2]) ^ 2
	return if d2 < pit.radius ^ 2 - pit.up ^ 2 then pit.up - math.sqrt(pit.radius ^ 2 - d2) else 0
end

-- The head at `now` for the eruption with `seed` (its window index): 95-125 studs out from CENTRE,
-- height 15-75 studs, a different start angle and wave each eruption.
function WurmPath.head(seed: number, now: number): any
	local phase = (seed * 2.39996) % (2 * math.pi) -- a golden-angle step per eruption
	local angle = phase + now * WurmPath.SPEED
	local radius = 110 + 15 * math.sin(now * 0.21 + seed)
	return {
		X = WurmPath.CENTRE[1] + math.cos(angle) * radius,
		Y = 45 + 30 * math.sin(now * (0.35 + (seed % 3) * 0.05) + phase),
		Z = WurmPath.CENTRE[2] + math.sin(angle) * radius,
	}
end

-- Body segment `i` (1 = behind the head) trails along the same path.
function WurmPath.segment(seed: number, now: number, i: number): any
	return WurmPath.head(seed, now - i * WurmPath.SEGMENT)
end

-- Ring `i` of 4: orbiting the head in its vertical plane, a quarter turn apart.
function WurmPath.ring(seed: number, now: number, i: number): any
	local head = WurmPath.head(seed, now)
	local a = now * WurmPath.RING_SPIN + (i - 1) * math.pi / 2
	local around = WurmPath.SPEED * now + (seed * 2.39996) % (2 * math.pi) -- the heading's normal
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
