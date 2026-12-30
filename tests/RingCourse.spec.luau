-- Ring Rush courses (#1756 G1): seeded courses, harder with difficulty; passes and stars.
local R = require("../templates/simulator/src/shared/RingCourse")

return function(t)
	t.test("a course is the same from its seed, and seeds differ", function()
		local a, b, c = R.course(7, 4), R.course(7, 4), R.course(8, 4)
		t.expect(#a.rings == R.RINGS and R.RINGS >= 40, "40 rings (#1756 upscale, was 20)")
		t.expect(
			a.rings[12].x == b.rings[12].x and a.rings[12].y == b.rings[12].y,
			"same seed, same course"
		)
		t.expect(a.rings[12].x ~= c.rings[12].x, "next seed, new course")
		for _, ring in a.rings do
			t.expect(
				ring.y >= R.BAND[1] and ring.y <= R.BAND[2] and ring.r >= 6,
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
		t.expect(
			sway == R.RINGS // 4 and easy.rings[4].sway == nil,
			"every 4th sways from difficulty 3"
		)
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

	-- #1756: the bigger course keeps the clock's shape: a clean line finishes with time in
	-- hand, a line twice as slow runs dry well into the course but before its end.
	t.test(
		"the clock lets a clean line finish and runs a 2x-slow line dry by the late rings",
		function()
			for _, d in { 1, 5, 10 } do
				for seed = 1, 20 do
					local function reached(k: number): number
						local left, x, y, z = R.START, 0, 40, 0
						for i, ring in R.course(seed, d).rings do
							left -= math.sqrt(
								(ring.x - x) ^ 2 + (ring.y - y) ^ 2 + (ring.z - z) ^ 2
							) / R.SPEED * k
							if left < 0 then
								return i - 1
							end
							left, x, y, z = left + R.BONUS, ring.x, ring.y, ring.z
						end
						return R.RINGS
					end
					t.expect(reached(1.4) == R.RINGS, "a 2-star pace finishes")
					local slow = reached(2)
					t.expect(slow < R.RINGS and slow >= R.RINGS * 0.55, `2x slow dries at {slow}`)
				end
			end
		end
	)
end
