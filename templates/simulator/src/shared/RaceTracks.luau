--!strict
-- The six Kite Race circuits (#1756 R1), one per early biome, unlocked by race level.
-- RaceTrack.at runs a closed spline through the control points; tighter tubes and more
-- climb on later tracks. Control points are WORLD studs in the live Kite Rush place
-- (RaceTrack.origin is the world frame, #1756): a pad-relative ~900-stud loop sat in one
-- corner of the plaza, and the owner asked for a course across the map. The Meadow Loop
-- (~7,700 studs, one lap) leaves high over the arcade pad, sweeps west over the hub, dives
-- past its north rim, climbs onto Windy Cliffs for the long boost straight to Storm Peak,
-- banks over the Peak's west shoulder, threads between the Peak and Crystal Canopy past the
-- treasure islet, dives low over the open sky back west and climbs home. Every point keeps
-- the tube's wall 30+ studs off map geometry (tests/RaceMapClearance.spec.luau, #1756 part 3).
-- The five later circuits follow the same pattern across their own islands, each a
-- 90-150 s lap with a tighter tube and higher climbs: the Cliff Slalom dives round Windy
-- Cliffs' north face and back through the gap below Storm Peak; the Storm Spiral climbs
-- round the Peak's far side; the Jelly Canopy Weave rings Crystal Canopy and dips toward
-- the Reef; the Reef Noodle Run soars over Sunset Reef, threads two outer islets and
-- dives under the Aurora bridge; the Toaster Orbit loops Starfall Summit up to 900 high.
local function p(x: number, y: number, z: number)
	return { x = x, y = y, z = z }
end

type P = { x: number, y: number, z: number }
type Track = {
	id: string,
	name: string,
	unlock: number,
	radius: number,
	speed: number?,
	points: { P },
}

-- stylua: ignore start
-- Every circuit is a cross-map lap now (#1756), so each pins the 60 studs/s cruise
-- (a ~2 min race; the 130 default ran them in under a minute).
local TRACKS: { Track } = {
	{ id = "meadow", name = "Meadow Loop", unlock = 1, radius = 18, speed = 60, -- a ~2 min
		-- cross-map lap at 60 (#1756); 130 ran it in under a minute
		points = { p(250, 490, 600), p(-250, 450, 330), p(-430, 350, -280), p(100, 240, -680), -- arcade, hub, the dive
			p(700, 320, -480), p(1300, 340, -430), p(1900, 350, -420), -- Windy Cliffs' boost straight
			p(2330, 420, -150), p(2380, 430, 350), p(2330, 400, 900), -- over Storm Peak's shoulder
			p(1750, 330, 1120), p(1200, 230, 1090), p(700, 470, 880) } }, -- the low run home
	{ id = "cliff", name = "Cliff Slalom", unlock = 3, radius = 16, speed = 60,
		points = { p(150, 380, -350), p(300, 230, -650), p(750, 260, -1250), p(1450, 220, -1100), p(2050, 330, -950),
			p(2450, 420, -650), p(2300, 440, -300), p(1850, 330, 50), p(1700, 260, 270), p(1250, 410, 220), p(750, 400, 120) } },
	{ id = "spiral", name = "Storm Spiral", unlock = 5, radius = 15, speed = 60,
		points = { p(1800, 300, -100), p(2100, 290, -650), p(2750, 520, -1000), p(3150, 580, -300), p(3100, 620, 500),
			p(2700, 560, 1000), p(2150, 640, 900), p(1650, 560, 500), p(1500, 420, 50) } },
	{ id = "jelly", name = "Jelly Canopy Weave", unlock = 8, radius = 14, speed = 60,
		points = { p(1300, 300, 1100), p(1850, 390, 980), p(2450, 420, 1200), p(2500, 600, 1800), p(2300, 650, 2300),
			p(1700, 450, 2350), p(1300, 300, 2650), p(900, 520, 2350), p(1000, 620, 1800) } },
	{ id = "reef", name = "Reef Noodle Run", unlock = 11, radius = 13, speed = 60,
		points = { p(200, 460, 1950), p(900, 450, 2150), p(1150, 600, 2750), p(800, 700, 3550), p(100, 680, 3850),
			p(-515, 600, 3220), p(-420, 240, 2850), p(-620, 210, 2450), p(-250, 380, 1980) } },
	{ id = "toaster", name = "Toaster Orbit", unlock = 15, radius = 12, speed = 60,
		points = { p(-1700, 600, 250), p(-2100, 850, -350), p(-2600, 700, -1000), p(-2150, 900, -1950),
			p(-1300, 880, -2000), p(-800, 650, -1500), p(-850, 500, -700), p(-1300, 450, -300) } },
}
-- stylua: ignore end

return table.freeze(TRACKS)
