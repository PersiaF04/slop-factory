-- PaperCraft (#852 C): the cut-paper sail, string and bow-tail shapes, checked without Roblox.
local PaperCraft = require("../packages/framework/src/PaperCraft")

local SEEDS = { "Shop", "Eggs", "Rebirth", "Daily", "Index", "Settings", "Trade", "Codes" }

return function(t)
	t.test("every sail leans a little, the same way each time", function()
		local left, right = 0, 0
		for _, seed in SEEDS do
			local tilt = PaperCraft.tilt(seed)
			t.expect(math.abs(tilt) >= PaperCraft.MIN_TILT, `{seed} hangs true ({tilt})`)
			t.expect(math.abs(tilt) <= PaperCraft.TILT, `{seed} leans too far ({tilt})`)
			t.expect(PaperCraft.tilt(seed) == tilt, `{seed} changes its lean`)
			if tilt < 0 then
				left += 1
			else
				right += 1
			end
		end
		t.expect(left > 0 and right > 0, "sails lean both ways across a HUD")
	end)

	t.test("a torn edge is notched within its depths and never flat", function()
		local edge = PaperCraft.tear("Shop", 200)
		t.expect(#edge == math.ceil(200 / PaperCraft.STEP), `one notch per step ({#edge})`)
		for i, d in edge do
			t.expect(d >= PaperCraft.NOTCH.min and d <= PaperCraft.NOTCH.max, `notch {i} is {d}`)
			t.expect(i == 1 or d ~= edge[i - 1], `notches {i - 1} and {i} are level`)
		end
		t.expect(#PaperCraft.tear("Shop", 4) == 2, "a tiny sail still gets two notches")
		local again = PaperCraft.tear("Shop", 200)
		local other = PaperCraft.tear("Eggs", 200)
		local same, differs = true, false
		for i in edge do
			same = same and again[i] == edge[i]
			differs = differs or other[i] ~= edge[i]
		end
		t.expect(same, "the same sail tears the same way")
		t.expect(differs, "two sails tear differently")
	end)

	t.test("stitches are centred dashes that fit the edge", function()
		local s = PaperCraft.stitches(100, 6, 4)
		t.expect(#s == 10, `10 dashes fit 100 px ({#s})`)
		t.expect(math.abs(s[1][1] - (100 - s[#s][2])) < 1e-9, "both margins match")
		for i, d in s do
			t.expect(d[2] - d[1] == 6, `dash {i} is 6 px`)
			t.expect(i == 1 or math.abs(d[1] - s[i - 1][2] - 4) < 1e-9, `gap before {i} is 4 px`)
		end
		t.expect(#PaperCraft.stitches(3, 6, 4) == 0, "an edge shorter than a dash has none")
	end)

	t.test("strings sway within bounds, still in calm air, out of step", function()
		for step = 0, 40 do
			local a = PaperCraft.sway("Shop", step / 10, 1)
			t.expect(math.abs(a) <= PaperCraft.SWAY + 1e-9, `swing {a} at {step / 10}s`)
			t.expect(PaperCraft.sway("Shop", step / 10, 0) == 0, "calm air holds the string still")
		end
		t.expect(
			math.abs(PaperCraft.sway("Shop", 0, 5)) <= PaperCraft.SWAY + 1e-9,
			"wind caps at 1"
		)
		t.expect(
			PaperCraft.sway("Shop", 0, 1) ~= PaperCraft.sway("Eggs", 0, 1),
			"strings out of step"
		)
	end)

	t.test("the bow tail fills bow by bow", function()
		local half = PaperCraft.bows(0.34, 10)
		t.expect(half.full == 3 and math.abs(half.part - 0.4) < 1e-9, `0.34 of 10 bows`)
		local done = PaperCraft.bows(1, 10)
		t.expect(done.full == 10 and done.part == 0, "a full bar ties every bow")
		t.expect(PaperCraft.bows(-1, 5).full == 0 and PaperCraft.bows(-1, 5).part == 0, "below 0")
		t.expect(PaperCraft.bows(3, 5).full == 5, "past 1 clamps to full")
		t.expect(PaperCraft.bows(0.6, 5).full == 3, "exact bow boundaries count as full")
	end)

	t.test("a journey path winds evenly left to right inside its box", function()
		local at = PaperCraft.winding(7)
		t.expect(#at == 7 and at[1][1] == 0 and at[7][1] == 1, "spans the box")
		local up, down = false, false
		for i, p in at do
			t.expect(p[2] >= 0.5 - PaperCraft.WIND - 1e-9 and p[2] <= 0.5 + PaperCraft.WIND + 1e-9)
			if i > 1 then
				t.expect(math.abs(p[1] - at[i - 1][1] - 1 / 6) < 1e-9, "even steps")
			end
			up, down = up or p[2] < 0.4, down or p[2] > 0.6
		end
		t.expect(up and down, "it winds both ways")
		t.expect(PaperCraft.winding(1)[1][1] == 0.5, "one node sits in the middle")
	end)

	t.test("the journey window keeps one claimed node behind the next", function()
		t.expect(PaperCraft.journeyStart(1, 50, 5) == 1, "the start of the track")
		t.expect(PaperCraft.journeyStart(10, 50, 5) == 9, "node 9 behind node 10")
		t.expect(PaperCraft.journeyStart(49, 50, 5) == 46, "never past the end")
		t.expect(PaperCraft.journeyStart(nil, 50, 5) == 46, "a finished track shows its end")
		t.expect(PaperCraft.journeyStart(2, 3, 5) == 1, "a track shorter than the window")
	end)
end
