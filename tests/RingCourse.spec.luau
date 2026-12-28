-- Ring Rush courses (#1756 G1): seeded courses, harder with difficulty; passes and stars.
local R = require("../templates/simulator/src/shared/RingCourse")

return function(t)
	t.test("a course is the same from its seed, and seeds differ", function()
		local a, b, c = R.course(7, 4), R.course(7, 4), R.course(8, 4)
		t.expect(#a.rings == R.RINGS, "20 rings")
		t.expect(
			a.rings[12].x == b.rings[12].x and a.rings[12].y == b.rings[12].y,
			"same seed, same course"
		)
		t.expect(a.rings[12].x ~= c.rings[12].x, "next seed, new course")
		for _, ring in a.rings do
			t.expect(
				ring.y >= 20 and ring.y <= 120 and ring.r >= 6,
				"in the sky band, never a pinhole"
			)
		end
		t.expect(a.stars[1] < a.stars[2], "3 stars needs the faster time")
	end)

	t.test("difficulty shrinks rings and adds swaying ones", function()
		local easy, hard = R.course(3, 1), R.course(3, 9)
		t.expect(hard.rings[10].r < easy.rings[10].r, "smaller")
		local sway = 0
		for _, ring in hard.rings do
			sway += if ring.sway then 1 else 0
		end
		t.expect(sway == 5 and easy.rings[4].sway == nil, "every 4th sways from difficulty 3")
		local ring = hard.rings[4]
		local x0 = R.at(ring, 0)
		local x1 = R.at(ring, (ring.period :: number) / 4)
		t.expect(
			x0 == ring.x and math.abs(x1 - ring.x - (ring.sway :: number)) < 1e-6,
			"swings by its sway"
		)
	end)

	t.test("passes add time, the inner circle more, and a skip breaks the combo", function()
		local ring = R.course(1, 1).rings[1]
		t.expect(R.through(ring, 0, ring.x, ring.y, ring.z) == "perfect", "dead centre")
		t.expect(R.through(ring, 0, ring.x + ring.r * 0.9, ring.y, ring.z) == "pass", "the rim")
		t.expect(R.through(ring, 0, ring.x + ring.r + 1, ring.y, ring.z) == nil, "outside")
		local run = R.pass(R.start(), 1, "perfect")
		t.expect(run.left == R.START + R.BONUS + R.PERFECT and run.combo == 1, "a perfect pass")
		run = R.pass(run, 2, "pass")
		t.expect(run.combo == 2 and R.pass(run, 1, "pass") == run, "chains; old rings don't count")
		run = R.pass(run, 4, "pass")
		t.expect(run.combo == 1 and run.next == 5, "skipping ring 3 breaks the combo")
	end)

	t.test("stars by time once every ring is through", function()
		local course = R.course(5, 2)
		local run = R.start()
		t.expect(R.stars(course, run, 1) == 0, "unfinished is no stars")
		for i = 1, R.RINGS do
			run = R.pass(run, i, "pass")
		end
		t.expect(R.stars(course, run, course.stars[1]) == 3, "3 stars")
		t.expect(R.stars(course, run, course.stars[2]) == 2, "2 stars")
		t.expect(R.stars(course, run, course.stars[2] + 1) == 1, "1 star")
	end)
end
