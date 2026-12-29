-- RaceFly (#1862 R2b): init mounts it with the view inside the race gate; the mover
-- anchors the character for the run, steers by held Actions binds or a phone swipe,
-- flies at RaceTrack.SPEED times the server's RaceSpeed attribute, and parks on the pad.
local fs = require("@lune/fs")

return function(t)
	t.test("the mover mounts with the view and sinks the steer keys only while armed", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local fly = fs.readFile("templates/simulator/src/client/RaceFly.luau")
		t.expect(init:find("RaceFly).mount(env, remotes, pad)", 1, true) ~= nil, "mounted")
		t.expect(fly:find('state.id ~= "race"', 1, true) ~= nil, "filters to the race")
		t.expect(fly:find("Anchored = true", 1, true) ~= nil, "the kite carries you")
		t.expect(fly:find('GetAttribute("RaceSpeed")', 1, true) ~= nil, "the server's multiplier")
		t.expect(fly:find("TouchSwipe", 1, true) ~= nil, "a swipe steers on phones")
		t.expect(fly:find("RaceFlyLeft", 1, true) and fly:find("DPadDown", 1, true), "steer binds")
		t.expect(fly:find("unbind(ContextActionService, b.name)", 1, true) ~= nil, "unbinds after")
		t.expect(
			fly:find("pad: BasePart", 1, true) and fly:find("PivotTo", 1, true),
			"parks back on the pad"
		)
	end)
end
