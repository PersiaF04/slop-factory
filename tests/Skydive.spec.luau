-- Kite skydiving flight (#1167): the drop point, the seeded ring path, ring crossings, the
-- steered velocity and the server's speed check.
local Skydive = require("../templates/simulator/src/shared/Skydive")

local SPEC = {
	from = "peak",
	height = 700,
	drift = 240,
	pad = 12,
	rings = { count = 6, radius = 12 },
	fall = { dive = 80, tuck = 140, glide = 14, steer = 55 },
	flare = { perfect = { 45, 75 }, good = { 25, 120 } },
	limit = 40,
}
local LAND, ISLAND = { x = 0, y = 100, z = 300 }, { x = 2168, y = 235, z = 300 }

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function(t)
	t.test("the drop is `height` over the pad, `drift` back toward the island", function()
		local drop = Skydive.drop(SPEC, LAND, ISLAND)
		t.expect(near(drop.x, 240) and near(drop.y, 800) and near(drop.z, 300), "toward +x")
		local over = Skydive.drop(SPEC, LAND, LAND)
		t.expect(near(over.y, 800) and near(over.x, 0), "no island direction: still a drop")
		t.expect(near(Skydive.drop(SPEC, LAND, ISLAND, 1600).y, 1700), "a site's own height")
	end)

	-- Kite Rush's upscaled course (#1756): >= 3x the old 700 x 240 column (6 rings) and every
	-- site's drop and rings clear of the islands but the hub (island centres, radius, + 50 studs).
	t.test("Kite Rush: a vast dive from every site, clear of the other islands", function()
		local KR = require("../games/kite-rush/Config") :: any
		local spec, ids = KR.dive, {}
		t.expect(spec.height * spec.drift >= 3 * 700 * 240 and spec.rings.count >= 18, "vast")
		for i, zone in KR.zones do
			ids[i] = zone.id
		end
		local isles = {
			cliffs = { 1050, -350, 300 },
			peak = { 2450, 150, 330 },
			canopy = { 1900, 1660, 300 },
			reef = { 420, 2935, 340 },
			aurora = { -1345, 2255, 300 },
		}
		local sites = require("../templates/simulator/src/shared/DiveCourse").sites(
			{ table.unpack(ids, 2) },
			spec.height
		)
		t.expect(#sites == 5 and sites[2].zone == spec.from, "five sites, the peak among them")
		for _, site in sites do
			local c = isles[site.zone]
			local drop = Skydive.drop(spec, spec.land, { x = c[1], y = 0, z = c[2] }, site.height)
			for _, p in { drop, table.unpack(Skydive.path(spec, drop, spec.land, 9)) } do
				for zone, o in isles do
					local d = math.sqrt((p.x - o[1]) ^ 2 + (p.z - o[2]) ^ 2)
					t.expect(d > o[3] + 50, `{site.zone}'s dive clears {zone} ({d})`)
				end
			end
		end
	end)

	t.test("rings step down from the drop to the good band's top and ease onto the pad", function()
		local drop = Skydive.drop(SPEC, LAND, ISLAND)
		local path = Skydive.path(SPEC, drop, LAND, 42)
		t.expect(#path == 6, "one centre per ring")
		local top = LAND.y + SPEC.flare.good[2]
		for i, ring in path do
			t.expect(ring.y < drop.y and ring.y > top, `ring {i} between drop and flare`)
			if i > 1 then
				t.expect(ring.y < path[i - 1].y, "each ring is lower")
				t.expect(ring.x < path[i - 1].x + Skydive.WANDER, "drifting toward the pad")
			end
			t.expect(math.abs(ring.z - LAND.z) <= Skydive.WANDER, "wander stays bounded")
		end
		local again = Skydive.path(SPEC, drop, LAND, 42)
		t.expect(again[3].x == path[3].x and again[3].z == path[3].z, "same seed, same path")
		local other = Skydive.path(SPEC, drop, LAND, 43)
		t.expect(other[3].z ~= path[3].z, "a new seed wanders elsewhere")
	end)

	t.test("a fall step crosses a ring only downward through its hoop", function()
		local ring = { x = 0, y = 500, z = 0 }
		local function step(ax, ay, bx, by)
			return Skydive.crosses({ x = ax, y = ay, z = 0 }, { x = bx, y = by, z = 0 }, ring, 12)
		end
		t.expect(step(0, 510, 0, 490), "straight through")
		t.expect(step(-20, 520, 20, 480), "slanting through the centre")
		t.expect(not step(30, 510, 30, 490), "beside the hoop")
		t.expect(not step(0, 490, 0, 510), "rising back up does not count")
		t.expect(not step(0, 530, 0, 510), "still above")
		t.expect(step(0, 500, 0, 480), "starting on the ring's level counts once")
		t.expect(not step(0, 500, 0, 500), "a level step never crosses")
	end)

	t.test("the steered velocity: look down to tuck, look out to steer, the kite glides", function()
		local down = Skydive.velocity(SPEC, false, { x = 0, y = -1, z = 0 })
		t.expect(near(down.y, -140) and near(down.x, 0) and near(down.z, 0), "a tuck")
		local level = Skydive.velocity(SPEC, false, { x = 1, y = 0, z = 0 })
		t.expect(near(level.y, -80) and near(level.x, 55), "a level look steers at full")
		local s = math.sqrt(0.5)
		local half = Skydive.velocity(SPEC, false, { x = 0, y = -s, z = s })
		t.expect(near(half.z, 55 * s) and near(half.y, -(80 + 60 * s)), "in between")
		local up = Skydive.velocity(SPEC, false, { x = 0, y = 1, z = 0 })
		t.expect(near(up.y, -80) and near(up.x, 0), "looking up never stops the fall")
		local glide = Skydive.velocity(SPEC, true, { x = 0, y = -s, z = -s })
		t.expect(near(glide.y, -14) and near(glide.z, -55), "the open kite glides forward")
	end)

	t.test("the speed check passes a fair dive and fails a teleport", function()
		local a = { x = 0, y = 800, z = 0 }
		t.expect(Skydive.top(SPEC) > 140, "steering adds to the tuck")
		t.expect(Skydive.plausible(SPEC, a, { x = 9, y = 785, z = 0 }, 1 / 10), "a fair step")
		t.expect(Skydive.plausible(SPEC, a, { x = 0, y = 794, z = 0 }, 0), "jitter only")
		t.expect(not Skydive.plausible(SPEC, a, { x = 0, y = 600, z = 0 }, 1 / 10), "a teleport")
		t.expect(not Skydive.plausible(SPEC, a, { x = 200, y = 800, z = 0 }, 1 / 2), "a dash")
	end)
end
