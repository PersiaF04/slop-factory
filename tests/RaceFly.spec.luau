-- RaceFly (#1862 R2b, #1902 R8-R10): init mounts it with the view inside the race
-- gate; the mover flies the UNANCHORED, client-owned rig free — PlatformStand plus a
-- matching velocity so physics replicates — input rotating the heading itself, with
-- only an idle nudge toward the next ring, a countdown-gated respawn for strays, and
-- the lobby flyover before GO.
local fs = require("@lune/fs")

return function(t)
	t.test("the mover mounts with the view and sinks the steer keys only while armed", function()
		local init = fs.readFile("templates/simulator/src/client/init.client.luau")
		local fly = fs.readFile("templates/simulator/src/client/RaceFly.luau")
		t.expect(init:find("RaceFly).mount(env, remotes, pad)", 1, true) ~= nil, "mounted")
		t.expect(fly:find('state.id ~= "race"', 1, true) ~= nil, "filters to the race")
		-- Anchored flight never replicated: the server's root stayed on the plaza (#1902 R8).
		t.expect(fly:find("Anchored = true", 1, true) == nil, "never anchored mid-race")
		t.expect(
			fly:find("PlatformStand = true", 1, true) and fly:find("PlatformStand = false", 1, true),
			"PlatformStand arms and restores"
		)
		t.expect(
			fly:find("AssemblyLinearVelocity = if live then d * speed", 1, true)
				and fly:find("AssemblyAngularVelocity = Vector3.zero", 1, true),
			"velocity matches the path so the owned sim replicates"
		)
		local sv = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			sv:find("RaceTrack.bound(", 1, true) and sv:find("lastPos[", 1, true),
			"the server bounds the path"
		)
		t.expect(fly:find('GetAttribute("RaceSpeed")', 1, true) ~= nil, "the server's multiplier")
		t.expect(fly:find("TouchSwipe", 1, true) ~= nil, "a swipe steers on phones")
		t.expect(fly:find("RaceFlyLeft", 1, true) and fly:find("DPadDown", 1, true), "steer binds")
		t.expect(fly:find("unbind(ContextActionService, b.name)", 1, true) ~= nil, "unbinds after")
		t.expect(
			fly:find("pad: BasePart", 1, true) and fly:find("PivotTo", 1, true),
			"parks back on the pad"
		)
	end)

	t.test("parks at the mouth, waits for a ready rig, rides the rail (#1902 R5+R9)", function()
		local fly = fs.readFile("templates/simulator/src/client/RaceFly.luau")
		t.expect(
			fly:find("u, ox, oy, stickX, stickY = 0, 0, 0, 0, 0", 1, true) ~= nil,
			"the park resets the rail's u and the offset"
		)
		t.expect(
			fly:find('state.phase == "racing" and not live', 1, true) ~= nil,
			"the flag's first sync re-asserts the park"
		)
		t.expect(
			fly:find("workspace.CurrentCamera", 1, true) ~= nil,
			"arms once character and camera exist"
		)
		t.expect(fly:find("if wantArm then", 1, true) ~= nil, "the frame loop retries a late rig")
		t.expect(
			fly:find("S.advance(u, speed, dt, lapLen)", 1, true) ~= nil
				and fly:find("S.clampOff(", 1, true) ~= nil
				and fly:find("S.frame(trackP", 1, true) ~= nil,
			"u advances the spline; the offset stays walled"
		)
		t.expect(
			fly:find("right * ox + up * oy", 1, true) ~= nil
				and fly:find("OFF_MAX", 1, true) ~= nil
				and fly:find("SLIDE", 1, true) ~= nil,
			"position is spline + right*x + up*y, clamped"
		)
		t.expect(
			fly:find("Thumbstick1", 1, true) ~= nil and fly:find("Angles(0, 0, -ix", 1, true) ~= nil,
			"the stick steers; the rig banks into the slide"
		)
		t.expect(
			fly:find("S.leash(", 1, true) == nil and fly:find("S.offSpline(", 1, true) == nil,
			"no leash: the rail can't be left"
		)
		t.expect(
			fly:find("CameraType = Enum.CameraType.Scriptable", 1, true) ~= nil
				and fly:find("cps[nextI]", 1, true) ~= nil
				and fly:find("CameraType = Enum.CameraType.Custom", 1, true) ~= nil,
			"the camera faces the next ring and hands back on disarm"
		)
	end)
end
