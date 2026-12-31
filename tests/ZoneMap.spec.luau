-- ZoneMap (#1181): node spots, the curved dotted route, states, tags, zoom and centring.
local fs = require("@lune/fs")
local ZoneMap = require("../templates/simulator/src/shared/ZoneMap")
local Rules = require("../templates/simulator/src/shared/Rules")
local KiteRush = require("../games/kite-rush/Config")

local ZONES = {
	{ id = "meadow", cost = 0 },
	{ id = "cliffs", cost = 5000 },
	{ id = "peak", cost = 30000 },
	{ id = "aurora", cost = 3.6e9, rebirths = 100 },
}

return function(t)
	t.test("Meadow sits at the bottom and every node climbs, inside the map", function()
		local points = ZoneMap.layout(ZONES)
		t.expect(#points == 4)
		for i, p in points do
			t.expect(p.x >= 0.2 and p.x <= 0.8, `node {i} stays off the edges`)
			t.expect(p.y > 0 and p.y < 1, `node {i} is on the canvas`)
			if i > 1 then
				t.expect(p.y < points[i - 1].y, `node {i} is above node {i - 1}`)
			end
		end
		t.expect(points[1].x ~= points[2].x, "the route is not a straight ladder")
		local again = ZoneMap.layout(ZONES)
		t.expect(again[3].x == points[3].x, "the same spots on every client")
		t.expect(ZoneMap.aspect(4) == 3 * ZoneMap.ROW + 2 * ZoneMap.PAD)
	end)

	t.test("the route is dotted between nodes, curved, and alternates its bow", function()
		local aspect = ZoneMap.aspect(#ZONES)
		local points = ZoneMap.layout(ZONES)
		local dots = ZoneMap.route(points[1], points[2], aspect, 1)
		t.expect(#dots >= 3, "enough dots to read as a route")
		local mid = dots[(#dots + 1) // 2]
		local straight = (points[1].x + points[2].x) / 2
		t.expect(math.abs(mid.x - straight) > 0.02, "the middle bows off the straight line")
		local other = ZoneMap.route(points[1], points[2], aspect, 2)
		t.expect((mid.x - straight) * (other[(#other + 1) // 2].x - straight) < 0, "legs alternate")
		t.expect(#ZoneMap.route(points[1], points[1], aspect, 1) == 0, "no dots on a zero leg")
	end)

	t.test("states: here, open, gated by rebirths, then ready or short", function()
		local function view(owned, here, have, rebirths)
			return { owned = owned, here = here, have = have, rebirths = rebirths }
		end
		t.expect(ZoneMap.state(ZONES[1], view(false, false, 0, 0)) == "open", "free is open")
		t.expect(ZoneMap.state(ZONES[1], view(false, true, 0, 0)) == "here")
		t.expect(ZoneMap.state(ZONES[2], view(false, false, 0, 0)) == "short")
		t.expect(ZoneMap.state(ZONES[2], view(false, false, 5000, 0)) == "ready")
		t.expect(ZoneMap.state(ZONES[2], view(true, false, 0, 0)) == "open")
		t.expect(ZoneMap.state(ZONES[4], view(false, false, 1e12, 99)) == "gated", "rebirths first")
	end)

	t.test("tags and actions: a tap is only ever an intent for the server", function()
		local abbreviate = Rules.abbreviate
		t.expect(ZoneMap.tag(ZONES[1], "here", abbreviate) == ZoneMap.TEXT.here)
		t.expect(ZoneMap.tag(ZONES[1], "open", abbreviate) == ZoneMap.TEXT.fly)
		t.expect(ZoneMap.tag(ZONES[4], "gated", abbreviate) == "Rebirth 100")
		t.expect(ZoneMap.tag(ZONES[2], "ready", abbreviate) == "Unlock 5.0K")
		t.expect(ZoneMap.tag(ZONES[3], "short", abbreviate) == "30.0K", "the price under the cloud")
		t.expect(ZoneMap.action("open") == "fly" and ZoneMap.action("ready") == "unlock")
		t.expect(ZoneMap.action("here") == nil and ZoneMap.action("short") == nil)
		t.expect(ZoneMap.action("gated") == nil)
	end)

	t.test("the frontier is the first zone not owned yet", function()
		t.expect(ZoneMap.frontier({ "here", "open", "short", "gated" }) == 3)
		t.expect(ZoneMap.frontier({ "open", "here" }) == nil, "every zone open")
	end)

	t.test("zoom steps and pinches stay in range; centring stays on the canvas", function()
		t.expect(ZoneMap.zoom(1, 1) == 1.5 and ZoneMap.zoom(1, -1) == ZoneMap.ZOOM.min)
		t.expect(ZoneMap.zoom(2, 5, true) == ZoneMap.ZOOM.max, "a big pinch caps")
		t.expect(ZoneMap.zoom(2, 0.75, true) == 1.5)
		t.expect(ZoneMap.centre(0.5, 1000, 200) == 400)
		t.expect(ZoneMap.centre(0.01, 1000, 200) == 0 and ZoneMap.centre(1, 1000, 200) == 800)
		t.expect(ZoneMap.centre(0.5, 100, 200) == 0, "a canvas smaller than the window")
	end)
	t.test("n zones (#1756): the spec's, then two past the farthest, the last WINDOW", function()
		local spec = #KiteRush.zones
		local early, from = ZoneMap.zones(KiteRush, 5)
		t.expect(#early == spec and from == 1 and early[spec].id == "final", "zone 5: the spec")
		local next2 = ZoneMap.zones(KiteRush, spec)
		t.expect(#next2 == spec + 2 and next2[spec + 2].id == `z{spec + 2}`, "two ahead")
		local deep, at = ZoneMap.zones(KiteRush, 5000)
		t.expect(#deep == ZoneMap.WINDOW and at == 5002 - ZoneMap.WINDOW + 1, "windowed")
		t.expect(deep[#deep].id == "z5002" and deep[1].n == at, "ends two past 5000")
		t.expect(ZoneMap.zones(KiteRush, 5000) == deep, "built once per reach")
		local route = ZoneMap.layout(deep)
		t.expect(#route == ZoneMap.WINDOW and ZoneMap.aspect(#deep) < 15, "the map stays small")
	end)
	t.test("the server's generated Zone_ flags follow the map's window and stay bounded", function()
		local first, flags = #KiteRush.zones + 1, {}
		local lo, hi, from, to = ZoneMap.flags(KiteRush, nil, 5000)
		t.expect(lo == from and hi == to and to == 5002, "a join flags only the window")
		t.expect(to - from + 1 == ZoneMap.WINDOW, "the window's size")
		t.expect(select(3, ZoneMap.flags(KiteRush, nil, 3)) == first, "never a spec zone")
		local player = {
			GetAttribute = function(self, name: string)
				return self.attrs[name]
			end,
			SetAttribute = function(self, name: string, value: any)
				self.attrs[name] = value
			end,
			attrs = {},
		}
		for far = 1, 200 do -- a session climbing 200 zones, flagged by the server's own call
			ZoneMap.setFlags(KiteRush, player, function(n)
				return `z{n}`
			end, far)
		end
		for name, value in player.attrs do
			local n = tonumber(name:match("^Zone_z(%d+)$"))
			t.expect(n ~= nil or name == "ZoneReach", `only zone flags and ZoneReach: {name}`)
			flags[n or 0] = if n then value else nil
		end
		t.expect(player.attrs.ZoneReach == 200, "ZoneReach records the farthest zone")
		lo, hi, from, to = ZoneMap.flags(KiteRush, nil, 200)
		local kept = 0
		for n in flags do
			kept += 1
			t.expect(n >= from and n <= to, `zone {n} left the window and was cleared`)
		end
		t.expect(
			kept == ZoneMap.WINDOW and flags[200] and not flags[201],
			"owned to 200, two ahead"
		)
		lo, hi, from = ZoneMap.flags(KiteRush, 200, 50) -- a lower farthest zone clears the top
		t.expect(lo == from and hi == 202, "both windows are swept")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(server:find("ZoneMap).setFlags(", 1, true) ~= nil, "the server's call")
	end)
	t.test("a locked zone's cloud is translucent and below its numbered marker", function()
		local s = fs.readFile("templates/simulator/src/client/ui/JourneyMap.luau")
		t.expect(
			s:find('top.Name, top.ZIndex = "Top", 6', 1, true) ~= nil,
			"the zone marker draws over the cloud"
		)
		t.expect(
			s:find("BackgroundTransparency = 0.38", 1, true) ~= nil,
			"the cloud is translucent"
		)
		t.expect(
			s:find("d.ZIndex = 2 + k", 1, true) ~= nil,
			"the cloud's highest puff stays under the marker"
		)
	end)
end
