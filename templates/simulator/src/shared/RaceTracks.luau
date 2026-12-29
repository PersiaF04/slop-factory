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
-- The five later circuits are still the old pad-sized loops until the next part of #1756
-- redraws them across their own islands; only the Meadow Loop is raced today.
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
local TRACKS: { Track } = {
	{ id = "meadow", name = "Meadow Loop", unlock = 1, radius = 18, speed = 60, -- a ~2 min
		-- cross-map lap at 60 (#1756); 130 ran it in under a minute
		points = { p(250, 490, 600), p(-250, 450, 330), p(-430, 350, -280), p(100, 240, -680), -- arcade, hub, the dive
			p(700, 320, -480), p(1300, 340, -430), p(1900, 350, -420), -- Windy Cliffs' boost straight
			p(2330, 420, -150), p(2380, 430, 350), p(2330, 400, 900), -- over Storm Peak's shoulder
			p(1750, 330, 1120), p(1200, 230, 1090), p(700, 470, 880) } }, -- the low run home
	{ id = "cliff", name = "Cliff Slalom", unlock = 3, radius = 16,
		points = { p(0, 50, 0), p(120, 80, 30), p(60, 60, 140), p(180, 90, 220), p(20, 70, 280), p(-100, 55, 140) } },
	{ id = "spiral", name = "Storm Spiral", unlock = 5, radius = 15, speed = 50, -- the
		-- tightest circuit: 65-stud ring gaps are under 1.2 s at the 60 default (#1902 R13)
		points = { p(0, 40, 0), p(140, 70, 60), p(100, 110, 200), p(-40, 140, 180), p(-110, 100, 60), p(-60, 60, -20) } },
	{ id = "jelly", name = "Crystal Canopy Weave", unlock = 8, radius = 14,
		points = { p(0, 60, 0), p(90, 40, 90), p(170, 70, 30), p(220, 45, 170), p(60, 75, 250), p(-80, 50, 120) } },
	{ id = "reef", name = "Reef Noodle Run", unlock = 11, radius = 13,
		points = { p(0, 30, 0), p(110, 35, 110), p(40, 30, 200), p(160, 40, 290), p(-30, 35, 260), p(-110, 30, 90) } },
	{ id = "toaster", name = "Toaster Orbit", unlock = 15, radius = 12,
		points = { p(0, 80, 0), p(130, 120, 20), p(190, 90, 150), p(90, 140, 250), p(-70, 100, 230), p(-130, 120, 80) } },
}
-- stylua: ignore end

return table.freeze(TRACKS)
