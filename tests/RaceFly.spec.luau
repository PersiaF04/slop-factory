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

	t.test("parks facing the first ring; respawns seat on course (#1902 R5+R11)", function()
		local fly = fs.readFile("templates/simulator/src/client/RaceFly.luau")
		t.expect(
			fly:find("CFrame.lookAt(at_, cps[nextI])", 1, true) ~= nil,
			"the park faces the first ring's offset centre, not the bare spline"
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
			fly:find("S.seat(trackP, nextI)", 1, true) ~= nil,
			"a stray re-seats ~70 studs before the required gate, never on its plane"
		)
		t.expect(
			fly:find("grace = RaceFly.GRACE", 1, true) and fly:find("NUDGE_HOT", 1, true) ~= nil,
			"a seat gets the grace window with a hot nudge"
		)
		t.expect(fly:find("RaceFly.LEAN", 1, true) ~= nil, "the prone glide pose")
		t.expect(
			fly:find("KiteMeshes", 1, true) ~= nil
				and fly:find("WeldConstraint", 1, true) ~= nil
				and fly:find("KiteLocker.tierIndex", 1, true) ~= nil,
			"the equipped tier kite welds massless under the rig - a hang-glider"
		)
		t.expect(
			fly:find("Thumbstick1", 1, true) ~= nil and fly:find("RaceFly.BANK", 1, true) ~= nil,
			"the stick steers; the rig banks into the turn"
		)
		t.expect(fly:find("S.leash(", 1, true) == nil, "no leash: the countdown is the only snap")
		t.expect(
			fly:find("CameraType = Enum.CameraType.Scriptable", 1, true) ~= nil
				and fly:find("S.chaseLook(", 1, true) ~= nil
				and fly:find("CameraType = Enum.CameraType.Custom", 1, true) ~= nil,
			"the chase rides the heading and hands back on disarm"
		)
	end)
end
