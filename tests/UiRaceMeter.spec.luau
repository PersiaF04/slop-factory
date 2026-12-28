-- UiRaceMeter (#1853 R3): the gust meter's art — the fill grows from the floor, the
-- notch marks the boost cost, the streak parks hidden at the top edge.
local FakeUi = require("./FakeUi")
local RaceMeter = require("../templates/simulator/src/client/ui/RaceMeter")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("the meter, its fill, the cost notch and the parked streak", function()
		local rbx = FakeUi.world()
		local art = RaceMeter.build(rbx, Theme, RaceTrack, {})
		t.expect(art.meter.Name == "Meter" and art.fill.AnchorPoint.Y == 1, "the art")
		local y = art.notch.Position.Y.Scale -- UDim2 stores scales as float32
		t.expect(math.abs(y - (1 - RaceTrack.BOOST.cost)) < 1e-4, "the notch at cost")
		t.expect(art.streak.Visible == false and art.streak.Position.Y.Scale == 0, "parked")
	end)
end
