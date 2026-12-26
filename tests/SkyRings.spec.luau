-- Sky Rings rules (#852 lane D): the trail schedule, ring spots, server-judged passes and the
-- once-per-trail shower.
local SkyRings = require("../templates/simulator/src/shared/SkyRings")

local SPEC = { every = 60, open = 20, count = 3, radius = 8, pay = 10, full = 2, rare = 0.25 }

return function(t)
	t.test("a trail opens every `every` seconds for `open` seconds", function()
		t.expect(SkyRings.trail(SPEC, 0) == 0 and SkyRings.trail(SPEC, 19.9) == 0, "open")
		t.expect(SkyRings.trail(SPEC, 20) == nil and SkyRings.trail(SPEC, 59) == nil, "between")
		t.expect(SkyRings.trail(SPEC, 125) == 2, "the third trail")
		t.expect(#SkyRings.validate(SPEC) == 0, "the fixture is valid")
		local overlap = table.clone(SPEC)
		overlap.open = 60
		t.expect(string.find(SkyRings.validate(overlap)[1], "open: must be under every", 1, true))
	end)

	t.test("ring spots are the same on every machine, in order along x, new each trail", function()
		local a, b = SkyRings.ring(SPEC, 4, 2, 42), SkyRings.ring(SPEC, 4, 2, 42)
		t.expect(a.x == b.x and a.y == b.y and a.z == b.z, "deterministic")
		t.expect(SkyRings.ring(SPEC, 4, 1, 42).x == -1 and SkyRings.ring(SPEC, 4, 3, 42).x == 1)
		for n = 0, 50 do
			local ring = SkyRings.ring(SPEC, n, 2, 42)
			t.expect(math.abs(ring.y) <= 1 and math.abs(ring.z) <= 1, "inside the unit box")
		end
		local other = SkyRings.ring(SPEC, 5, 2, 42)
		t.expect(other.y ~= a.y or other.z ~= a.z, "the next trail wanders elsewhere")
	end)

	t.test("passes count in order, once each, near the centre, and only while open", function()
		local state = { trail = -1, passed = 0 }
		t.expect(select(2, SkyRings.pass(SPEC, state, 30, 1, 0)) == "no trail is open")
		t.expect(select(2, SkyRings.pass(SPEC, state, 61, 2, 0)) == "ring 1 is next", "order")
		t.expect(select(2, SkyRings.pass(SPEC, state, 61, 1, 8.5)) == "missed the ring")
		t.expect(SkyRings.pass(SPEC, state, 61, 1, 8) == true and state.trail == 1, "on the edge")
		t.expect(select(2, SkyRings.pass(SPEC, state, 62, 1, 0)) == "ring 2 is next", "once")
		t.expect(SkyRings.pass(SPEC, state, 63, 2, 3) and state.passed == 2)
		t.expect(SkyRings.pass(SPEC, state, 121, 1, 0) and state.passed == 1, "a new trail")
	end)

	t.test("settle pays once per trail: a Train per ring, x full and a rare roll on all", function()
		local state = { trail = 1, passed = 2 }
		local breeze, rare = SkyRings.settle(SPEC, state, 5, 0)
		t.expect(breeze == 100 and rare == false, "2 rings x 10 x 5, no rare when partial")
		t.expect(SkyRings.settle(SPEC, state, 5, 0) == 0, "paid once")
		t.expect(select(2, SkyRings.pass(SPEC, state, 65, 3, 0)) == "this trail has paid")
		local whole = { trail = 2, passed = 3 }
		breeze, rare = SkyRings.settle(SPEC, whole, 5, 0.1)
		t.expect(breeze == 300 and rare == true, "3 x 10 x 5 x 2 and a rare under 0.25")
		t.expect(select(2, SkyRings.settle(SPEC, { trail = 3, passed = 3 }, 5, 0.25)) == false)
		t.expect(SkyRings.settle(SPEC, { trail = 4, passed = 0 }, 5, 0) == 0, "no rings, no pay")
	end)

	t.test("a full trail's rare critter is one of the zone's above the commonest rarity", function()
		local config = {
			zones = { { id = "meadow" }, { id = "cliffs" } },
			collection = {
				rarities = { { name = "Common" }, { name = "Rare" } },
				collectibles = {
					{ id = "puff", rarity = "Common" },
					{ id = "moth", rarity = "Rare" },
					{ id = "hawk", rarity = "Rare", zone = "cliffs" },
					{ id = "lynx", rarity = "Rare", zone = "cliffs" },
				},
			},
		}
		t.expect(SkyRings.critter(config, "meadow", 0.99) == "moth", "no zone means the first")
		t.expect(SkyRings.critter(config, "cliffs", 0) == "hawk")
		t.expect(SkyRings.critter(config, "cliffs", 0.99) == "lynx")
		t.expect(SkyRings.critter(config, "peak", 0.5) == nil, "a zone with none")
	end)
end
