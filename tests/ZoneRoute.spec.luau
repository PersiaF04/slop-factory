-- ZoneRoute (#1205): the zone bar's kite-route rules — where the route stands, its line, the
-- ticks it pops, the ready glow and kite hover bounds, and every zone emblem on its coin.
local ZoneRoute = require("../templates/simulator/src/shared/ZoneRoute")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local ZONES = {
	{ id = "meadow", name = "Meadow", cost = 0 },
	{ id = "cliffs", name = "Windy Cliffs", cost = 5000 },
	{ id = "peak", name = "Storm Peak", cost = 30000 },
	{ id = "canopy", name = "Crystal Canopy", cost = 400000 },
	{ id = "moon", name = "Moon", cost = 1.7e17, space = true },
	{ id = "ring", name = "Ring Road", cost = 6e19, space = true },
}
local function owning(...)
	local set = {}
	for _, id in { ... } do
		set[id] = true
	end
	return function(id: string)
		return set[id] == true
	end
end

return function(t)
	t.test("a fresh save stands on the free zone, working toward the first priced one", function()
		local s = ZoneRoute.state(ZONES, owning(), 3600)
		t.expect(s.here.id == "meadow" and s.next and s.next.id == "cliffs")
		t.expect(s.pct == 72 and not s.ready, `pct {s.pct}`)
		t.expect(ZoneRoute.label(s, "All zones!") == "Windy Cliffs 72%", ZoneRoute.label(s, ""))
		t.expect(ZoneRoute.fill(ZoneRoute.state(ZONES, owning(), 0)) == ZoneRoute.MIN_FILL)
	end)

	t.test("the price in hand is ready: 100% and no further, even with more", function()
		local s = ZoneRoute.state(ZONES, owning("cliffs"), 90000)
		t.expect(s.here.id == "cliffs" and s.next and s.next.id == "peak")
		t.expect(s.ready and s.progress == 1 and s.pct == 100)
		t.expect(not ZoneRoute.state(ZONES, owning(), 4999).ready, "one short is not ready")
		t.expect(ZoneRoute.state(ZONES, owning(), 4999).pct == 99, "and never rounds up to 100")
		local gated = { ZONES[1], { id = "aurora", name = "Aurora", cost = 10, rebirths = 100 } }
		t.expect(not ZoneRoute.state(gated, owning(), 50, 99).ready, "short of its rebirths")
		t.expect(ZoneRoute.state(gated, owning(), 50, 100).ready, "and ready once they're met")
	end)

	t.test("every zone owned: the last zone, a full route and the done line", function()
		local s = ZoneRoute.state(ZONES, owning("cliffs", "peak", "canopy", "moon", "ring"), 1)
		t.expect(s.here.id == "ring" and s.next == nil and s.progress == 1 and not s.ready)
		t.expect(ZoneRoute.label(s, "All zones!") == "All zones!")
	end)

	t.test("ticks sit in fifths and pop once as the kite passes them", function()
		t.expect(ZoneRoute.tick(1) == 0.2 and ZoneRoute.tick(ZoneRoute.SEGMENTS) == 1)
		local got = ZoneRoute.crossed(0.1, 0.65)
		t.expect(#got == 3 and got[1] == 1 and got[3] == 3, `got {#got}`)
		t.expect(#ZoneRoute.crossed(0.9, 0.1) == 0, "an unlock's drop pops nothing")
		t.expect(ZoneRoute.reached(5, 1) and not ZoneRoute.reached(5, 0.99), "the preview at 100%")
	end)

	t.test("the glow breathes between its bounds; the kite hovers, still in no wind", function()
		local g = ZoneRoute.GLOW
		t.expect(ZoneRoute.glow(0) == g.low, "starts faint")
		t.expect(math.abs(ZoneRoute.glow(g.period / 2) - g.high) < 1e-9, "brightest halfway")
		for i = 0, 40 do
			local x = ZoneRoute.glow(i * 0.17)
			t.expect(x <= g.low + 1e-9 and x >= g.high - 1e-9, `glow {x}`)
			local lift, tilt = ZoneRoute.bob(i * 0.17, 1)
			t.expect(lift <= 0 and lift >= -ZoneRoute.BOB.lift - 1e-9, `lift {lift}`)
			t.expect(math.abs(tilt) <= ZoneRoute.BOB.tilt + 1e-9, `tilt {tilt}`)
			local still, flat = ZoneRoute.bob(i * 0.17, 0)
			t.expect(still == 0 and flat == 0, "no wind, no hover")
		end
	end)

	t.test("zones pick their family's emblem", function()
		local config = { zones = ZONES }
		local A = ZoneRoute.ART
		t.expect(
			ZoneRoute.art(config, "meadow") == A.meadow
				and ZoneRoute.art(config, "cliffs") == A.cliff
		)
		t.expect(
			ZoneRoute.art(config, "peak") == A.storm and ZoneRoute.art(config, "canopy") == A.isle
		)
		t.expect(
			ZoneRoute.art(config, "moon") == A.moon and ZoneRoute.art(config, "ring") == A.planet
		)
		t.expect(ZoneRoute.art(config, nil) == A.meadow, "the hub or a fresh join is the first")
	end)

	t.test("every emblem is token-cut and stays on its round coin", function()
		for name, icon in ZoneRoute.ART do
			t.expect(Theme.base[icon.chit] ~= nil and #icon.pieces >= 4, `{name} medallion`)
			for i, piece in icon.pieces do
				t.expect(Theme.base[piece.tone] ~= nil, `{name}[{i}] tone is a token`)
				t.expect(piece.tone ~= icon.chit, `{name}[{i}] reads on its medallion`)
				local ex, ey = Icons.extent(piece)
				local dx = math.max(math.abs(piece.x - ex - 0.5), math.abs(piece.x + ex - 0.5))
				local dy = math.max(math.abs(piece.y - ey - 0.5), math.abs(piece.y + ey - 0.5))
				t.expect(dx <= 0.45 and dy <= 0.45, `{name}[{i}] inside the coin's square`)
				local cx, cy = piece.x - 0.5, piece.y - 0.5
				t.expect(math.sqrt(cx * cx + cy * cy) <= 0.3, `{name}[{i}] centred on the coin`)
			end
		end
	end)
end
