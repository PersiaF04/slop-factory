-- MapView (#1181, #1756): the zone map is built on the first open, reused while the farthest
-- zone stays put, and destroyed and rebuilt with ZoneMap.zones' window once ZoneReach moves.
local Config = require("../games/kite-rush/Config")
local MapView = require("../templates/simulator/src/client/MapView")
local ZoneMap = require("../templates/simulator/src/shared/ZoneMap")

return function(t)
	t.test("the zone map builds once per reach and lists that reach's window", function()
		local attrs, built, dropped, opened = {}, {}, 0, 0
		local player, map = {}, {}
		function player.GetAttribute(_, name: string)
			return attrs[name]
		end
		function map.destroy()
			dropped += 1
		end
		local open = MapView.opener({ player = player }, function(d)
			table.insert(built, d)
			return table.clone(map)
		end, { config = Config, map = ZoneMap }, function()
			opened += 1
		end)
		open()
		open()
		t.expect(
			#built == 1 and opened == 2 and built[1].player == player,
			"built once, opened twice"
		)
		t.expect(
			built[1].from == 1 and #built[1].zones == #Config.zones,
			"the spec's zones at first"
		)
		attrs.ZoneReach = 60
		open()
		local zones, from = ZoneMap.zones(Config, 60)
		t.expect(
			#built == 2 and dropped == 1,
			"a new farthest zone destroys the old map, then rebuilds"
		)
		local last = built[2].zones[#zones]
		t.expect(built[2].from == from and last.id == zones[#zones].id, "reach 60's window")
	end)
end
