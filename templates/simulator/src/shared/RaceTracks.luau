--!strict
-- The six Kite Race circuits (#1756 R1), one per early biome, unlocked by race level. Control
-- points are studs from the zone's race pad; RaceTrack.at runs a closed spline through them.
-- Tighter tubes and more climb on later tracks; each is about 900 studs a lap.
local function p(x: number, y: number, z: number)
	return { x = x, y = y, z = z }
end

-- stylua: ignore start
local TRACKS = {
	{ id = "meadow", name = "Meadow Loop", unlock = 1, radius = 18,
		points = { p(0, 40, 0), p(150, 50, 40), p(200, 60, 180), p(80, 55, 260), p(-90, 45, 200), p(-120, 40, 60) } },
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
