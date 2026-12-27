-- SkyQuilt (#1311): the Patchwork Sky pulls every island round the hub into one landmass.
local SkyQuilt = require("../templates/simulator/src/shared/SkyQuilt")

local HUB = { name = "1_Hub", centre = { x = 0, y = 44, z = 300 }, radius = 400, level = 100 }

local function patch(name: string, x: number, z: number, radius: number, level: number)
	return { name = name, centre = { x = x, y = level, z = z }, radius = radius, level = level }
end

-- Studs of sky between two circles' edges on the level.
local function gap(a: any, ra: number, b: any, rb: number): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) - ra - rb
end

return function(t)
	t.test("the seed decides every step, and nothing to place places nothing", function()
		t.expect(SkyQuilt.unit("a", "b") == SkyQuilt.unit("a", "b"), "the same every time")
		t.expect(SkyQuilt.unit("a", "b") ~= SkyQuilt.unit("a", "c"), "each key its own")
		local u = SkyQuilt.unit("patchwork-1", "x")
		t.expect(u >= 0 and u < 1, "in [0, 1)")
		t.expect(#SkyQuilt.ring("s", HUB, {}) == 0, "an empty ring")
	end)

	t.test("a crowded ring is the tightest that fits, never overlapping", function()
		local patches = {}
		for i = 1, 10 do -- ten big islands cannot all touch a hub 400 studs round
			local a = i * 0.6
			table.insert(
				patches,
				patch(`{i}_Isle`, math.cos(a) * 3000, 300 + math.sin(a) * 3000, 330, 100 + i * 60)
			)
		end
		local placed = SkyQuilt.ring("patchwork-1", HUB, patches)
		t.expect(#placed == 10, "one place per patch")
		local closest = math.huge
		for i, at in placed do
			local j = i % #placed + 1
			local between = gap(at, patches[i].radius, placed[j], patches[j].radius)
			t.expect(
				between >= SkyQuilt.GAP - 1e-6,
				`{i} and {j} stay {SkyQuilt.GAP} apart: {between}`
			)
			closest = math.min(closest, between)
			local off = gap(at, 330, HUB.centre, HUB.radius)
			t.expect(off >= SkyQuilt.GAP - 1e-6, `{i} clears the hub: {off}`)
			for k, other in placed do
				t.expect(k == i or gap(at, 330, other, 330) >= SkyQuilt.GAP - 1e-6, `{i} off {k}`)
			end
		end
		t.expect(closest < SkyQuilt.GAP + 1, `the ring is pulled tight: {closest}`)
		local bearing = math.atan2(placed[1].z - 300, placed[1].x)
		t.expect(math.abs(bearing - 0.6) < 1e-6, "on its own bearing from the hub")
	end)

	t.test("a few small patches each sit GAP off the hub, levelled onto it", function()
		local patches =
			{ patch("2_Dune", 900, 300, 100, 150), patch("3_Moon", -900, 300, 120, 540) }
		local a = SkyQuilt.ring("patchwork-1", HUB, patches)
		local b = SkyQuilt.ring("patchwork-1", HUB, patches)
		for i, at in a do
			local off = gap(at, patches[i].radius, HUB.centre, HUB.radius)
			t.expect(math.abs(off - SkyQuilt.GAP) < 1e-6, `{i} sits right at the gap: {off}`)
			local lift = at.y - patches[i].centre.y - (HUB.level - patches[i].level)
			t.expect(math.abs(lift) <= SkyQuilt.LIFT, `{i} steps at most LIFT: {lift}`)
			t.expect(at.x == b[i].x and at.y == b[i].y and at.z == b[i].z, `{i} is seeded`)
		end
		t.expect(a[1].x > 0 and math.abs(a[1].z - 300) < 1e-6, "the first stays on its side")
		t.expect(
			a[1].y ~= SkyQuilt.ring("patchwork-2", HUB, patches)[1].y,
			"another event, another step"
		)
		local one = SkyQuilt.ring("s", HUB, { patches[1] })
		t.expect(math.abs(gap(one[1], 100, HUB.centre, 400) - SkyQuilt.GAP) < 1e-6, "a lone patch")
	end)
end
