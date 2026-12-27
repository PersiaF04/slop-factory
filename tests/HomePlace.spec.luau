-- The way home from the AFK island and event places: Dev testers land back on Dev, everyone
-- else on Live (Persia's playtest: Back from the dune place opened the unpublished Live place).
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	local config = { publish = { devPlaceId = 11, livePlaceId = 22 } }
	t.test("a Dev visitor goes back to Dev, anyone else to Live", function()
		t.expect(Rules.homePlace(config, 11) == 11, "from Dev")
		t.expect(Rules.homePlace(config, 22) == 22, "from Live")
		t.expect(Rules.homePlace(config, nil) == 22, "unknown source")
		t.expect(Rules.homePlace({}, 11) == nil, "no publish block")
	end)
end
