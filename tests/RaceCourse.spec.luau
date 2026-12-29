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
	end)
end
