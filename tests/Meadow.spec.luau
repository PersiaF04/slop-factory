-- Meadow (#1217): the meadow sway's budget, bend, pivot and hash cells.
local Meadow = require("../templates/simulator/src/shared/Meadow")

return function(t)
	local k = Meadow.TUNING

	t.test("low-end phones sway nothing, phones fewer than desktops", function()
		t.expect(Meadow.budget({ lowEnd = true, smallScreen = true }) == 0)
		t.expect(Meadow.budget({ smallScreen = true }) == Meadow.BUDGET.phone)
		t.expect(Meadow.budget({}) == Meadow.BUDGET.default and Meadow.budget(nil) > 0)
		t.expect(Meadow.BUDGET.phone < Meadow.BUDGET.default)
	end)

	t.test("stalks bend from their foot, a bloom from its stem's", function()
		t.expect(Meadow.drop("Tuft", 3.4) == 1.7 and Meadow.drop("Stem", 2.25) == 1.125)
		t.expect(Meadow.drop("Bloom", 1.375) == Meadow.BLOOM, "a bloom's foot is its stem's")
		t.expect(math.abs(Meadow.BLOOM - (1.25 + 2.25 / 2)) < 1e-9, "the map's flower: +1.25")
		t.expect(Meadow.NAMES.Tuft and Meadow.NAMES.Stem and Meadow.NAMES.Bloom)
	end)

	t.test("the bend leans down the wind, gusts roll, and it stops when gated", function()
		local lo, hi = math.huge, -math.huge
		for i = 0, 200 do
			local a = Meadow.bend(10, 20, i * 0.05)
			lo, hi = math.min(lo, a), math.max(hi, a)
		end
		t.expect(lo >= math.rad(k.lean - k.flutter) - 1e-9, "never leans into the wind")
		t.expect(hi <= math.rad(k.lean + k.gust + k.flutter) + 1e-9, "never past a full gust")
		t.expect(hi - lo > math.rad(k.gust / 2), "the gust front shows")
		local apart = false
		for i = 1, 10 do
			apart = apart or math.abs(Meadow.bend(0, 0, 2) - Meadow.bend(i * 7, 0, 2)) > 0.01
		end
		t.expect(apart, "neighbouring stalks are not in step")
		local w = Meadow.WIND
		t.expect(Meadow.bend(10, 20, 3, true) == 0, "still under reduced motion")
		t.expect(math.abs(w.x * w.x + w.z * w.z - 1) < 1e-3, "the wind is a unit vector")
	end)

	t.test("points share a cell only inside one cell's span", function()
		t.expect(Meadow.cell(1, 1) == Meadow.cell(k.cell - 1, k.cell - 1))
		t.expect(Meadow.cell(1, 1) ~= Meadow.cell(k.cell + 1, 1), "x splits cells")
		t.expect(Meadow.cell(1, 1) ~= Meadow.cell(1, k.cell + 1), "z splits cells")
		t.expect(Meadow.cell(-1, -1) ~= Meadow.cell(1, 1), "negative coordinates get their own")
		t.expect(Meadow.cell(4000, -3000) ~= Meadow.cell(-3000, 4000))
	end)
end
