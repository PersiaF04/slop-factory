-- MapView (#1181, #1756): the zone map is built on the first open, reused while the farthest
-- zone stays put, and rebuilt with ZoneMap.zones' window once ZoneReach moves.
local Config = require("../games/kite-rush/Config")
local MapView = require("../templates/simulator/src/client/MapView")
local ZoneMap = require("../templates/simulator/src/shared/ZoneMap")

return function(t)
	t.test("the zone map builds once per reach and lists that reach's window", function()
		local attrs: { [string]: any } = {}
		local player = {}
		function player:GetAttribute(name: string)
			return attrs[name]
		end
		local built, destroyed, opened = {}, 0, 0
		local open = MapView.opener({ player = player }, function(d)
			table.insert(built, d)
			return {
				destroy = function()
					destroyed += 1
				end,
			}
		end, { config = Config, map = ZoneMap }, function()
			opened += 1
		end)
		open()
		open()
		t.expect(#built == 1 and opened == 2, "built on the first open, reused on the second")
		t.expect(
			built[1].from == 1 and #built[1].zones == #Config.zones,
			"the spec's zones before any reach"
		)
		t.expect(built[1].player == player and built[1].env ~= nil, "env and player come from env")
		attrs.ZoneReach = 60
		open()
		local zones, from = ZoneMap.zones(Config, 60)
		t.expect(
			#built == 2 and destroyed == 1,
			"a new farthest zone destroys the old map, listeners and all, then rebuilds"
		)
		t.expect(
			built[2].from == from and #built[2].zones == #zones,
			"the rebuilt map lists reach 60's window"
		)
		t.expect(
			built[2].zones[#zones].id == zones[#zones].id,
			"up to the zones ahead of the farthest"
		)
	end)
end
