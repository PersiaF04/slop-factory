-- RaceCourse (#1862 R2b): init mounts it inside the race gate with the view and the
-- mover; it draws the tube the world was missing — CHECKPOINTS ring bodies on the
-- closed spline plus faint guide cylinders, and the sync's `next` lights one ring.
local fs = require("@lune/fs")

return function(t)
	t.test("the course builds rings and a faint tube and lights the next", function()
		local mount = fs.readFile("templates/simulator/src/client/RaceMount.luau")
		local course = fs.readFile("templates/simulator/src/client/RaceCourse.luau")
		t.expect(
			mount:find(
				"RaceCourse).mount(env, remotes, pad, require(script.Parent.RingBodies))",
				1,
				true
			) ~= nil,
			"mounted with the ring bodies"
		)
		t.expect(course:find("RingBodies", 1, true) ~= nil, "the G3 ring bodies")
		t.expect(course:find("S.CHECKPOINTS", 1, true) ~= nil, "a ring per checkpoint")
		t.expect(course:find("BulkMoveTo", 1, true) ~= nil, "one batch move")
		t.expect(course:find('state.id ~= "race"', 1, true) ~= nil, "filters to the race")
		t.expect(
			course:find("COLORS.next", 1, true) and course:find("COLORS.far", 1, true),
			"the next lit, the rest faint"
		)
		t.expect(course:find("`Leg{k}`", 1, true) ~= nil, "one Leg model per checkpoint (#1756)")
		-- Endless tracks (#1756): the course redraws the synced track; the server picks it.
		t.expect(course:find("Gen.get(Gen.find(id)", 1, true) ~= nil, "redraws the synced track")
		t.expect(course:find("leg:Destroy()", 1, true) ~= nil, "the old track's legs go")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(server:find("RaceTrackGen.pick(", 1, true) ~= nil, "the round's pick")
		t.expect(server:find("data.raceDaily = day", 1, true) ~= nil, "the daily is marked flown")
	end)

	t.test("while racing only the legs around the next ring show (#1756)", function()
		local RaceCourse = require("../templates/simulator/src/client/RaceCourse")
		local n, shown = 16, {}
		for k = 1, n do
			t.expect(RaceCourse.shown(k, 0, n), "between rounds every leg shows")
			shown[k] = RaceCourse.shown(k, 1, n)
		end
		t.expect(shown[16] and shown[1] and shown[4], "one behind, the next and three ahead")
		t.expect(not shown[5] and not shown[15] and not shown[9], "the far legs are parked")
		t.expect(RaceCourse.shown(2, 15, n) and not RaceCourse.shown(3, 15, n), "wraps the line")
		-- Guide chords every GUIDE_STEP studs bend with the spline: a cross-map lap needs
		-- far more than the old two per checkpoint.
		t.expect(RaceCourse.GUIDE_STEP <= 80, "chords short enough to follow the curve")
	end)
end
