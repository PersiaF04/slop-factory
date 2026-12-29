-- Sky Rings rules (#852 lane D): the trail schedule, ring spots, server-judged passes and the
-- once-per-trail shower.
local fs = require("@lune/fs")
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

	t.test("flyBy sends each ring once, in order, when the kite is within its radius", function()
		local anchor, run = { x = 0, y = 0, z = 0 }, { trail = -1, next = 1 }
		local function at(i: number, off: number): any
			local spot = SkyRings.spot(SPEC, anchor, 1, i, 42)
			return { x = spot.x + off, y = spot.y, z = spot.z }
		end
		t.expect(SkyRings.flyBy(SPEC, run, 1, at(2, 0), anchor, 42) == nil, "ring 1 comes first")
		t.expect(
			SkyRings.flyBy(SPEC, run, 1, at(1, SPEC.radius + 0.5), anchor, 42) == nil,
			"too far"
		)
		local guided = { trail = -1, next = 1 }
		t.expect(SkyRings.flyBy(SPEC, guided, 1, at(1, SPEC.radius * 1.2), anchor, 42, true) == 1)
		t.expect(SkyRings.flyBy(SPEC, run, 1, at(1, SPEC.radius), anchor, 42) == 1, "on the edge")
		t.expect(SkyRings.flyBy(SPEC, run, 1, at(1, 0), anchor, 42) == nil, "sent once")
		t.expect(SkyRings.flyBy(SPEC, run, 1, at(2, 0), anchor, 42) == 2)
		t.expect(SkyRings.flyBy(SPEC, run, 1, at(3, 0), anchor, 42) == 3)
		t.expect(SkyRings.flyBy(SPEC, run, 1, at(3, 0), anchor, 42) == nil, "the trail is done")
		local first = SkyRings.spot(SPEC, anchor, 2, 1, 42)
		t.expect(
			SkyRings.flyBy(SPEC, run, 2, first, anchor, 42) == 1,
			"a new trail starts at ring 1"
		)
	end)

	t.test("the client draws rings where the server judges them and sends PassRing", function()
		-- The ring trail moved to client/RingsView (#1756 split); init only mounts it.
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		t.expect(init:find("require(script.RingsView).mount(env)", 1, true) ~= nil, "mounted")
		local client = fs.readFile("templates/simulator/src/client/RingsView.luau")
		local server = fs.readFile("templates/simulator/src/server/Rings.luau")
		for _, needle in
			{ "SkyRings.spot(spec, anchor, n, i, seed)", "passRing:FireServer(through)" }
		do
			t.expect(client:find(needle, 1, true) ~= nil, needle)
		end
		t.expect(server:find("SkyRings.spot(spec, anchor, n, i, seed)", 1, true) ~= nil, "server")
		-- PlayerKites flies a kite about 2-10 studs above its player: every ring must be in reach.
		local sky = SkyRings.SKY
		t.expect(sky.lift + sky.span.y <= 12 and sky.lift - sky.span.y >= 4, "rings at kite height")
		local kites = fs.readFile("games/kite-rush/client/PlayerKites.client.luau")
		t.expect(kites:find('me:SetAttribute("KiteAt", kite.pos)', 1, true) ~= nil, "Kite Rush")
	end)

	-- #1756 upscale: Kite Rush's trail covers 3x+ the old 120 x 60 sky with 15+ rings, a
	-- snaking path a 16-stud walk flies inside `open`, and pays for its time, not its size.
	t.test("Kite Rush's trail is vast, flyable in its window and paid by the second", function()
		local spec, s = require("../games/kite-rush/Config").rings, SkyRings.SKY.span
		t.expect(spec.count >= 15 and (2 * s.x) * (2 * s.z) >= 3 * 120 * 60, "3x the footprint")
		t.expect(SkyRings.SKY.ahead - s.x >= -60, "the west end stays where it was, off the hub")
		local anchor, longest = { x = 0, y = 0, z = 0 }, 0
		for n = 0, 200 do
			local path, last = 0, nil
			for i = 1, spec.count do
				local at = SkyRings.spot(spec, anchor, n, i, 4242)
				if last then
					path += math.sqrt(
						(at.x - last.x) ^ 2 + (at.y - last.y) ^ 2 + (at.z - last.z) ^ 2
					)
				end
				last = at
			end
			longest = math.max(longest, path)
		end
		t.expect(longest / 16 <= spec.open * 0.7, `a {longest} stud trail walks inside the window`)
		local perSecond = spec.count * spec.pay * spec.full / spec.open
		t.expect(
			perSecond <= 5 * 20 * 2 / 20,
			"a full trail pays no more a second than 5 x 20 in 20 s"
		)
	end)
end
