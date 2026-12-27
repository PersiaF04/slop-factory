-- Kite Locker stage (#1191): the camera backs off to fit any kite, never inside a tiny one.
local KiteStage = require("../templates/simulator/src/client/ui/KiteStage")

return function(t)
	t.test("bigger kites sit further back; a tiny one still gets a margin", function()
		local fov = KiteStage.FOV
		t.expect(KiteStage.distance(12, fov) > KiteStage.distance(6, fov), "bigger is further")
		t.expect(KiteStage.distance(0, fov) == KiteStage.distance(0.5, fov), "a floor")
		t.expect(KiteStage.distance(6, fov) > 6, "the whole kite fits")
	end)
end
