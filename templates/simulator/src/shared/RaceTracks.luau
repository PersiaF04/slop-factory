--!strict
-- The six Kite Race circuits (#1756 R1), unlocked by race level; RaceTrackGen carries on
-- past them. RaceTrack.at runs a closed spline through the control points, which are
-- WORLD studs in the live Kite Rush place (RaceTrack.origin is the world frame). The owner
-- asked for courses across the whole map ("it needs to be more vast", #1756), so:
-- the Grand Sky Tour (~15,900 studs, one ~2 min lap at 130 studs/s) leaves over the arcade
-- pad, crosses Windy Cliffs, dives low on the boost straight to Storm Peak, climbs over its
-- summit, threads past Crystal Canopy, climbs over Sunset Reef, dives under the Reef bridge,
-- rises over Aurora Drift, drops under the Thunder bridge, climbs over Thunder Forge and
-- Starfall Summit and dives home south of the hub. The later five each span at least half
-- the map in a 9,000-11,300-stud lap: the Cliff Slalom weaves Windy Cliffs' islets out to
-- Storm Peak's far side; the Storm Spiral rings Storm Peak and Crystal Canopy; the Jelly
-- Canopy Weave runs Crystal Canopy to Aurora Drift past the reef; the Reef Noodle Run swings
-- out over the outer reef islets to Thunder Forge; the Toaster Orbit circles Starfall and
-- Thunder Forge. Every wall keeps a ring (radius x RING_SCALE) plus 30 studs off map
-- geometry (tests/RaceMapClearance.spec.luau); radius never drops under RaceTrack.FLOOR.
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
-- Every circuit is a whole-map lap flown at the 130 studs/s cruise (#1902 R12, #1756).
local TRACKS: { Track } = {
	{ id = "grand", name = "Grand Sky Tour", unlock = 1, radius = 22, speed = 130,
		points = { p(250, 490, 600), p(810, 470, -260), p(1620, 310, -580), -- pad, Windy Cliffs, the dive
			p(2400, 640, 220), p(2130, 480, 1060), p(1420, 420, 1610), -- over Storm Peak, past Crystal Canopy
			p(700, 800, 2550), p(-240, 320, 2460), p(-1280, 650, 2320), -- over the Reef, under its bridge, Aurora
			p(-2030, 290, 1730), p(-2340, 920, 770), p(-2150, 590, -370), -- under the bridge, over Thunder Forge
			p(-1450, 920, -1200), p(-650, 400, -650), p(-200, 480, 250) } }, -- over Starfall, the dive home
	{ id = "cliff", name = "Cliff Slalom", unlock = 3, radius = 20, speed = 130,
		points = { p(200, 450, 850), p(1040, 450, 430), p(1320, 350, -320), p(710, 360, -1120), p(1600, 300, -1150),
			p(2350, 330, -950), p(3040, 540, -300), p(3140, 640, 500), p(2650, 720, 1200), p(1900, 430, 1150), p(1300, 480, 950) } },
	{ id = "spiral", name = "Storm Spiral", unlock = 5, radius = 19, speed = 130,
		points = { p(1650, 380, -410), p(2600, 340, -860), p(3250, 620, -10), p(2950, 820, 800), p(2600, 500, 1550),
			p(2200, 820, 2250), p(1300, 460, 2450), p(1000, 360, 1650), p(1500, 640, 800), p(1140, 420, 150) } },
	{ id = "jelly", name = "Crystal Canopy Weave", unlock = 8, radius = 18, speed = 130,
		points = { p(1300, 360, 1150), p(2450, 450, 1300), p(2550, 660, 2100), p(1500, 390, 2350), p(900, 820, 3250),
			p(-320, 820, 3550), p(-1240, 540, 2950), p(-1800, 620, 2200), p(-900, 360, 1650), p(0, 500, 1650), p(700, 330, 1450) } },
	{ id = "reef", name = "Reef Noodle Run", unlock = 11, radius = 17, speed = 130,
		points = { p(600, 520, 2250), p(1050, 660, 3000), p(300, 780, 3550), p(-820, 670, 3350), p(-1620, 360, 2750),
			p(-2350, 520, 2050), p(-2820, 870, 1110), p(-1970, 520, 410), p(-1300, 360, 950), p(-600, 470, 1750) } },
	{ id = "toaster", name = "Toaster Orbit", unlock = 15, radius = 16, speed = 130,
		points = { p(-1500, 540, 380), p(-2800, 740, 580), p(-3060, 620, -250), p(-2500, 520, -1050), p(-2000, 780, -1850),
			p(-1000, 880, -1850), p(-450, 420, -1300), p(50, 320, -700), p(-900, 470, -250) } },
}
-- stylua: ignore end

return table.freeze(TRACKS)
