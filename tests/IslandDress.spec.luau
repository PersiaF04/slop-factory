-- Island dressing (#1168): the seeded plan of cliffs and waterfalls round a hand-built island.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local MapKit = require("../packages/framework/src/MapKit")
local IslandDress = require("../templates/simulator/src/server/IslandDress")

local LOBES = { -- a centre disc and two lobes, like the map's islands
	{ x = 0, z = 0, top = 100, radius = 100 },
	{ x = 120, z = 0, top = 100, radius = 60 },
	{ x = 0, z = -110, top = 100, radius = 50 },
}

return function(t)
	t.test("the Kite Rush hub reads as its grass discs, the biggest first", function()
		local file = fs.readFile("games/kite-rush/map/KiteRushMap.rbxm")
		local hub = roblox.deserializeModel(file)[1].Zones["1_Meadow_Hub"]
		local discs = IslandDress.discs(hub)
		t.expect(#discs == 10, `{#discs} discs`)
		t.expect(
			math.abs(discs[1].radius - 369) < 1 and math.abs(discs[1].top - 100.5) < 1,
			"centre"
		)
		t.expect(discs[1].radius > discs[2].radius, "sorted")
	end)

	t.test("the reach follows the union of the discs", function()
		t.expect(math.abs(IslandDress.reach(LOBES, 0) - 180) < 1e-6, "out through the east lobe")
		t.expect(math.abs(IslandDress.reach(LOBES, math.pi) - 100) < 1e-6, "the centre disc west")
		t.expect(math.abs(IslandDress.reach(LOBES, -math.pi / 2) - 160) < 1e-6, "the north lobe")
	end)

	t.test("a plan is seeded, banded under the rim and keeps waterfalls off bridges", function()
		local others = { { x = 1000, z = 0 } } -- a bridge heads east
		local a = IslandDress.plan(LOBES, others, MapKit.random(7), 24)
		local b = IslandDress.plan(LOBES, others, MapKit.random(7), 24)
		local c = IslandDress.plan(LOBES, others, MapKit.random(8), 24)
		t.expect(#a.cliffs == 24 * #IslandDress.TIERS, `{#a.cliffs} slabs`)
		t.expect(a.cliffs[5].height == b.cliffs[5].height, "same seed, same island")
		t.expect(a.cliffs[5].height ~= c.cliffs[5].height, "another seed, another island")
		for _, s in a.cliffs do
			t.expect(s.y + s.height / 2 < 100, "every slab hangs below the grass")
			local out = math.sqrt(s.x * s.x + s.z * s.z)
			t.expect(out <= IslandDress.reach(LOBES, s.angle), "and inside the rim")
		end
		t.expect(#a.falls == IslandDress.FALLS, `{#a.falls} waterfalls`)
		for _, f in a.falls do
			local off = math.abs((f.angle + math.pi) % (2 * math.pi) - math.pi)
			t.expect(off > math.rad(IslandDress.CLEAR), "no waterfall on the bridge's heading")
			local out = math.sqrt(f.x * f.x + f.z * f.z) - IslandDress.reach(LOBES, f.angle)
			for _, s in a.cliffs do
				local face = math.sqrt(s.x * s.x + s.z * s.z) + IslandDress.TIERS[s.tier].depth / 2
				local lip = face
					- IslandDress.reach(LOBES, s.angle)
					+ s.height / 2 * math.sin(math.rad(8))
				t.expect(out > lip, "the sheet falls clear of the cliff slabs")
			end
		end
		t.expect(a.falls[1].angle ~= a.falls[2].angle, "two different edges")
	end)
end
