-- DailySpin (#295): one free spin a server day, earned by play, spent once, odds shown.
local DailySpin = require("../packages/framework/src/DailySpin")

local PRIZES = {
	{ name = "Small", weight = 15, amount = 1 },
	{ name = "Big", weight = 4, amount = 5 },
	{ name = "Huge", weight = 1, amount = 20 },
}

return function(t)
	t.test("the spin is earned by play and spent once a day", function()
		local data = {}
		t.expect(DailySpin.left(data, 100, 300) == 300, "an old save starts today at zero")
		t.expect(DailySpin.spin(data, 100, 300, PRIZES, math.random) == nil, "not earned yet")
		DailySpin.play(data, 100, 200)
		DailySpin.play(data, 100, -50)
		t.expect(DailySpin.left(data, 100, 300) == 100, "negative time never counts")
		DailySpin.play(data, 100, 150)
		t.expect(DailySpin.left(data, 100, 300) == 0, "ready")
		local prize = DailySpin.spin(data, 100, 300, PRIZES, function()
			return 0
		end)
		t.expect(prize and prize.name == "Small", "the first slice at 0")
		t.expect(DailySpin.left(data, 100, 300) == nil, "used")
		t.expect(DailySpin.spin(data, 100, 300, PRIZES, math.random) == nil, "only once")
		t.expect(DailySpin.left(data, 101, 300) == 300, "tomorrow starts fresh")
	end)

	t.test("prizes follow their weights, edge draws included", function()
		local function draw(r: number): string
			local data = {}
			DailySpin.play(data, 1, 10)
			return (DailySpin.spin(data, 1, 10, PRIZES, function()
				return r
			end) :: any).name
		end
		t.expect(draw(0.749) == "Small" and draw(0.75) == "Big" and draw(0.949) == "Big")
		t.expect(draw(0.95) == "Huge" and draw(0.99999) == "Huge")
	end)

	t.test("a needs list pays one spin per threshold, extras after", function()
		local data = {}
		local needs = { 100, 300 }
		DailySpin.play(data, 5, 150)
		t.expect(DailySpin.spin(data, 5, needs, PRIZES, math.random) ~= nil, "first spin pays")
		t.expect(DailySpin.left(data, 5, needs) == 150, "second needs its own seconds")
		t.expect(DailySpin.spin(data, 5, needs, PRIZES, math.random) == nil, "second unearned")
		DailySpin.play(data, 5, 150)
		t.expect(DailySpin.left(data, 5, needs) == 0, "second ready")
		t.expect(DailySpin.spin(data, 5, needs, PRIZES, math.random) ~= nil, "second pays")
		t.expect(DailySpin.left(data, 5, needs) == nil, "the day's free spins are spent")
	end)

	t.test("a bought extra spin needs no play and survives tomorrow", function()
		local data = {}
		DailySpin.grant(data, 1, 2)
		t.expect(DailySpin.extra(data, 1) == 2, "two extras held")
		t.expect(DailySpin.left(data, 1, { 100 }) == 0, "an extra is ready with no play")
		t.expect(DailySpin.spin(data, 1, { 100 }, PRIZES, math.random) ~= nil, "extra pays")
		t.expect(DailySpin.extra(data, 1) == 1, "one extra spent")
		DailySpin.play(data, 1, 100)
		DailySpin.spin(data, 1, { 100 }, PRIZES, math.random)
		t.expect(DailySpin.extra(data, 1) == 1, "a ready free spin goes before an extra")
		t.expect(DailySpin.extra(data, 2) == 1, "the unspent extra carries to tomorrow")
		t.expect(DailySpin.spin(data, 2, { 100 }, PRIZES, math.random) ~= nil, "extra pays then")
	end)

	t.test("a save whose old boolean used is true counts one spin spent", function()
		local data = { spin = { day = 7, played = 400, used = true } }
		t.expect(DailySpin.left(data, 7, { 100, 300 }) == 0, "the second spin is next")
	end)

	t.test("odds rows give every slice's chance", function()
		local rows = table.concat(DailySpin.rows(PRIZES), "|")
		t.expect(rows == "Small 75%|Big 20%|Huge 5%", rows)
		local thirds = DailySpin.rows({
			{ name = "A", weight = 1, amount = 1 },
			{ name = "B", weight = 2, amount = 1 },
		})
		t.expect(thirds[1] == "A 33.3%", thirds[1])
	end)
end
