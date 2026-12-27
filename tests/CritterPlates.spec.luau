-- CritterPlates (#1192): critter levels, the plate cap, the distance fade, bob and pick order.
local CritterPlates = require("../templates/simulator/src/shared/CritterPlates")
local Fuse = require("../templates/simulator/src/shared/Fuse")

return function(t)
	t.test("a critter's level counts its fused form and its enchant", function()
		t.expect(CritterPlates.level({ id = "a" }) == 1 and CritterPlates.level(nil) == 1)
		t.expect(CritterPlates.level({ form = "golden" }) == 2)
		t.expect(CritterPlates.level({ form = "storm_charged", enchant = "luck" }) == 4)
		t.expect(CritterPlates.level({ form = "unknown" }) == 1, "an unknown form adds none")
		for i, form in Fuse.FORMS do
			t.expect(CritterPlates.FORMS[i] == form, "forms stay in Fuse order")
		end
	end)

	t.test("low-end phones show the fewest plates", function()
		t.expect(CritterPlates.cap({ lowEnd = true, smallScreen = true }) == 3)
		t.expect(CritterPlates.cap({ smallScreen = true }) == 5)
		t.expect(CritterPlates.cap({}) == 8 and CritterPlates.cap(nil) == 8)
	end)

	t.test("slots centre on the root, behind and above it", function()
		local x1, y, z = CritterPlates.slot(1, 3)
		local x2 = CritterPlates.slot(2, 3)
		local x3 = CritterPlates.slot(3, 3)
		t.expect(x2 == 0 and x1 == -x3 and x3 == CritterPlates.TUNING.spacing)
		t.expect(y == 7 and z == 5, "the old World.pets offset")
	end)

	t.test("plates fade out smoothly with distance", function()
		local k = CritterPlates.TUNING
		t.expect(CritterPlates.fade(0) == 0 and CritterPlates.fade(k.near) == 0)
		t.expect(CritterPlates.fade(k.far) == 1 and CritterPlates.fade(k.far * 3) == 1)
		local mid = CritterPlates.fade((k.near + k.far) / 2)
		t.expect(math.abs(mid - 0.5) < 1e-9, "halfway is half faded")
		t.expect(CritterPlates.fade(k.near + 1) < CritterPlates.fade(k.near + 2), "monotone")
	end)

	t.test("bob stays small, out of step between slots, and still when gated", function()
		local k = CritterPlates.TUNING
		for i = 0, 40 do
			t.expect(math.abs(CritterPlates.bob(i / 10, 1)) <= k.bob + 1e-9)
		end
		t.expect(CritterPlates.bob(0.3, 1) ~= CritterPlates.bob(0.3, 2), "slots out of step")
		t.expect(CritterPlates.bob(0.3, 1, true) == 0, "reduced motion holds still")
	end)

	t.test("your own critters first, then nearest, ties by order, capped and in range", function()
		local far = CritterPlates.TUNING.far
		local picked = CritterPlates.pick({
			{ key = "theirs-near", distance = 3, order = 1 },
			{ key = "mine-far", distance = 30, mine = true, order = 2 },
			{ key = "tie-b", distance = 10, order = 4 },
			{ key = "tie-a", distance = 10, order = 3 },
			{ key = "gone", distance = far, order = 5 },
		}, 4)
		t.expect(#picked == 4 and picked[1] == "mine-far" and picked[2] == "theirs-near")
		t.expect(picked[3] == "tie-a" and picked[4] == "tie-b", "equal distances keep order")
		t.expect(#CritterPlates.pick({ { key = 1, distance = 1, order = 1 } }, 0) == 0)
		t.expect(not table.find(picked, "gone"), "out of range never shows")
	end)
end
