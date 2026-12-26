-- The dune place's HUD (#1017): every slot fits every screen, a 390-wide phone first, and the
-- dune place's server takes over only where publish.eventPlaceIds.dune names it.
local fs = require("@lune/fs")
local Fit = require("../packages/framework/src/device/Fit")
local Slots = require("../templates/simulator/src/shared/Slots")

return function(t)
	t.test("every dune slot fits every screen, a 390-wide phone first", function()
		local findings = Fit.audit(Slots)
		t.expect(#findings == 0, table.concat(findings, "; "))
		for _, name in { "duneBar", "duneNotice", "duneBack", "duneTrain" } do
			t.expect(Slots[name] and Slots[name].dune, name)
		end
	end)
	t.test("the server runs the dune place only on its own place id", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local at = string.find(
			server,
			'game.PlaceId == Rules.eventPlaceId(Config :: any, "dune")',
			1,
			true
		)
		t.expect(at ~= nil, "gated on the place id")
		t.expect(string.find(server, "require(script.Dune).start({", at, true) ~= nil)
	end)
end
