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

	-- A round island's ground: `top` within `half` studs of (x, z), open sky past it.
	local function disc(
		x: number,
		z: number,
		half: number,
		top: number
	): (number, number) -> number?
		return function(px: number, pz: number): number?
			return if (px - x) ^ 2 + (pz - z) ^ 2 <= half * half then top else nil
		end
	end

	t.test("a rim is where a patch's ground ends, walking in from its circle", function()
		local isle = patch("2_Isle", 0, 0, 200, 150)
		isle.ground = disc(0, 0, 150, 150)
		local out, top = SkyQuilt.rim(isle, { x = 0, z = 0 }, { x = 1, z = 0 })
		t.expect(out == 148 and top == 150, `the last sample inside the edge: {out}`)
		local aside = SkyQuilt.rim(isle, { x = 0, z = 120 }, { x = 1, z = 0 })
		t.expect(aside == 88, `a line beside the middle meets the edge sooner: {aside}`)
		isle.ground = function(x: number, z: number): number?
			return if x * x + z * z <= 100 * 100
				then 150
				elseif x < 150 then 150 + SkyQuilt.FLOOR + 1
				else nil
		end
		local cliff, high = SkyQuilt.rim(isle, { x = 0, z = 0 }, { x = 1, z = 0 })
		t.expect(cliff == nil and high == 167, "a cliff at the edge takes no bridge")
		isle.ground = nil
		t.expect(SkyQuilt.rim(isle, { x = 0, z = 0 }, { x = 0, z = 1 }) == nil, "no ground, no rim")
	end)

	t.test("bridges join the hub to each patch and ring neighbours, rim to rim", function()
		local hub = table.clone(HUB)
		hub.ground = disc(0, 300, 380, 100)
		local patches = {}
		for i = 1, 6 do -- six islands, near enough round the hub to bridge each other
			local a = i * 1.1
			local p = patch(`{i + 1}_Isle`, math.cos(a) * 2000, 300 + math.sin(a) * 2000, 300, 140)
			p.ground = disc(p.centre.x, p.centre.z, 280, 144)
			table.insert(patches, p)
		end
		local placed = SkyQuilt.ring("patchwork-1", hub, patches)
		local bridges = SkyQuilt.bridges(hub, patches, placed)
		local spokes, rings = 0, 0
		for _, b in bridges do
			local run = math.sqrt((b.to.x - b.from.x) ^ 2 + (b.to.z - b.from.z) ^ 2)
			t.expect(run >= SkyQuilt.GAP - 1e-6, `{b.a} to {b.b} spans the gap: {run}`)
			local slope = math.deg(math.atan(math.abs(b.to.y - b.from.y) / run))
			t.expect(slope <= SkyQuilt.SLOPE, `{b.a} to {b.b} is walkable: {slope}`)
			if b.a == "1_Hub" then
				spokes += 1
				t.expect(b.from.y == 100, "it leaves the hub at its ground")
				local i = tonumber(string.sub(b.b, 1, 1)) - 1
				local land = 144 + placed[i].y - 140
				t.expect(math.abs(b.to.y - land) < 1e-9, "it lands on the moved isle's ground")
			else
				rings += 1
			end
		end
		t.expect(spokes == 6, `a spoke from the hub to each: {spokes}`)
		t.expect(rings == 6, `and one to each ring neighbour: {rings}`)
		local ground = patches[2].ground
		patches[2].ground = nil
		t.expect(#SkyQuilt.bridges(hub, patches, placed) == 9, "an isle with no rim gets no bridge")
		patches[2].ground = function(x: number, z: number): number?
			-- a lip of cliff right on the edge: the middle line hits it, a line 40 aside slips
			-- in under it (its first sample lands just inside the lip)
			local c = patches[2].centre
			local d = math.sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2)
			return if d > 281 then nil elseif d > 279.2 then 400 else 144
		end
		local aside = SkyQuilt.bridges(hub, patches, placed)
		t.expect(#aside == 12, `every pair still bridged, the cliff's 40 aside: {#aside}`)
		local lanes = SkyQuilt.LANES
		SkyQuilt.LANES = { 0 }
		local straight = #SkyQuilt.bridges(hub, patches, placed)
		SkyQuilt.LANES = lanes
		t.expect(straight == 9, `straight through, the cliff stops all three: {straight}`)
		patches[2].ground = ground
		local slope = SkyQuilt.SLOPE
		SkyQuilt.SLOPE = 1
		local steep = SkyQuilt.bridges(hub, patches, placed)
		SkyQuilt.SLOPE = slope
		t.expect(#steep < #bridges, "a span steeper than SLOPE isn't laid")
		local pair = { patches[1], patches[4] } -- either side of the hub: spokes only
		local across = SkyQuilt.bridges(hub, pair, SkyQuilt.ring("patchwork-1", hub, pair))
		t.expect(
			#across == 2 and across[1].a == "1_Hub" and across[2].a == "1_Hub",
			"no cut across"
		)
	end)

	t.test("a shore is the median edge height and the farthest ground, felt round", function()
		local isle = patch("2_Isle", 0, 0, 500, 150)
		isle.ground = function(x: number, z: number): number?
			local d = math.sqrt(x * x + z * z)
			if z > 0 and math.abs(x) < 40 and d < 300 then
				return 400 -- a mountain spur on a few bearings: the median ignores it
			end
			return if d <= 300 then 120 else nil
		end
		local level, radius = SkyQuilt.shore(isle)
		t.expect(level == 120, `the shore's height: {level}`)
		t.expect(radius == 300 + SkyQuilt.STEP * 4, `its reach, and some to spare: {radius}`)
		isle.ground = nil
		t.expect(SkyQuilt.shore(isle) == nil, "no ground, no shore")
	end)

	t.test("a fixed plaza holds its place, and the ring closes round it GAP clear", function()
		local plaza = patch("Arcade", 500, 500, 80, 100)
		plaza.fixed = true
		local patches = { plaza }
		for i = 1, 7 do
			table.insert(patches, patch(`{i + 1}_Isle`, i * 900, i * -700, 380, 100 + i * 40))
		end
		local placed = SkyQuilt.ring("patchwork-1", HUB, patches)
		t.expect(placed[1].x == 500 and placed[1].y == 100 and placed[1].z == 500, "unmoved")
		t.expect(placed[1] ~= plaza.centre, "a copy, never the patch's own table")
		for i, at in placed do
			for k, other in placed do
				local between = gap(at, patches[i].radius, other, patches[k].radius)
				t.expect(k == i or between >= SkyQuilt.GAP - 1e-6, `{i} and {k}: {between}`)
			end
			local off = gap(at, patches[i].radius, HUB.centre, HUB.radius)
			t.expect(i == 1 or off >= SkyQuilt.GAP - 1e-6, `{i} clears the hub: {off}`)
		end
	end)
end
