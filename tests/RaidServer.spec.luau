-- The Sovereign raid's wiring (#981): taps count only on a pad; init starts it from the spec.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local RaidServer = require("../templates/simulator/src/server/RaidServer")

local v = roblox.Vector3.new

return function(t)
	t.test("a tap counts for the pad the player stands on, and none off the pads", function()
		local pads = { { Position = v(0, 0, 0) }, { Position = v(30, 0, 0) } }
		t.expect(RaidServer.padAt(pads, v(31, 3, 2)) == 2, "on the second pad")
		t.expect(RaidServer.padAt(pads, v(15, 3, 0)) == nil, "between pads: no shield")
		t.expect(RaidServer.padAt(pads, v(0, 40, 0)) == nil, "flying over: no shield")
	end)
	t.test("init starts the raid only for a spec event raid; the HUD hears RaidSync", function()
		local init = fs.readFile("templates/simulator/src/server/init.server.luau")
		local guard = init:find("if spec.event and spec.event.raid then", 1, true)
		local start = init:find("require(script.RaidServer).start({", 1, true)
		t.expect(guard and start and start > guard, "started inside the event gate")
		local server = fs.readFile("templates/simulator/src/server/RaidServer.luau")
		t.expect(server:find('"RaidSync"', 1, true) and server:find('"RaidTap"', 1, true))
	end)
end
