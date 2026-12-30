-- ZoneSource (#1756 U-ZONES): banding, virtual window, ZoneGen seam and short costs.
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")
local ZoneMap = require("../templates/simulator/src/shared/ZoneMap")
local ZS = require("../templates/simulator/src/client/ui/ZoneSource")

return function(t)
	t.test("bands, virtual window, ZoneGen seam and short costs (zones 16..500)", function()
		local a, r, p = ZoneMap.aspect(500), ZoneMap.ROW, ZoneMap.PAD
		t.expect(ZS.band(1) == 1 and ZS.band(6) == 2 and ZS.band(500) == 100)
		t.expect(ZS.landmark(16, Config) ~= nil and ZS.landmark(17, Config) == nil)
		t.expect(ZS.bandY(4, 500, a, r, p) > 0 and ZS.name(1, Config) == Config.zones[1].name)
		for _, w in { { 250, 242, 258 }, { 1, 16, 24 }, { 500, 492, 500 } } do
			local lo, hi = ZS.window(w[1], 16, 500)
			t.expect(lo == w[2] and hi == w[3])
		end
		for _, n in { 1, 16, 250, 500 } do
			t.expect(ZS.centreZone(ZS.point(n, 500, a, r, p).y, 500, r, p) == n)
		end
		t.expect(ZS.cost(500, Config) > ZS.cost(16, Config) and ZS.byId("z16", Config).id == "z16")
		local function cs()
			return 4.2e18
		end
		ZS.use({ name = tostring, cost = cs, landmark = tostring })
		local z, v = ZS.zone(16, Config), { open = false, balance = 0, rebirths = 0 }
		local c = ZoneGates.card(z, "short", v, "Breeze", Rules.abbreviate)
		t.expect(ZS.name(16, Config) == "16" and ZS.landmark(16, Config) == "16")
		t.expect(c.price == "4.2Qi Breeze" and ZoneMap.tag(z, "short", Rules.abbreviate) == "4.2Qi")
		ZS.use(nil)
	end)
end
