-- RaceFly (#1862 R2b, #1902 R8): init mounts it with the view inside the race gate; the
-- mover flies the UNANCHORED, client-owned rig — PlatformStand plus a matching linear
-- velocity so physics replicates to the server — steered by held Actions binds or a
-- phone swipe over a spline assist, at RaceTrack.SPEED times the RaceSpeed attribute.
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

	t.test(
		"parks at the mouth, waits for a ready rig, leashes to the last ring (#1902 R5)",
		function()
			local fly = fs.readFile("templates/simulator/src/client/RaceFly.luau")
			t.expect(
				fly:find("CFrame.lookAt(track[1], track[2])", 1, true) ~= nil,
				"parks aimed past ring 1"
			)
			t.expect(
				fly:find('state.phase == "racing" and not live', 1, true) ~= nil,
				"the flag's first sync re-asserts the park"
			)
			t.expect(
				fly:find("workspace.CurrentCamera", 1, true) ~= nil,
				"arms once character and camera exist"
			)
			t.expect(
				fly:find("if wantArm then", 1, true) ~= nil,
				"the frame loop retries a late rig"
			)
			t.expect(
				fly:find("S.offSpline", 1, true) ~= nil
					and fly:find("S.leash(trackP", 1, true) ~= nil,
				"the leash trips past 2 radii for 1.5 s (RaceTrack.leash's clock)"
			)
			t.expect(
				fly:find("S.along(trackP", 1, true)
					and fly:find("S.steer(", 1, true)
					and fly:find("RaceFly.ASSIST", 1, true)
					and fly:find("LOOKAHEAD", 1, true)
					and fly:find("base = CFrame.lookAt(Vector3.zero", 1, true),
				"the assist blends the persistent basis toward the spline ahead"
			)
			t.expect(
				fly:find("CameraType = Enum.CameraType.Scriptable", 1, true) ~= nil
					and fly:find("cps[nextI]", 1, true) ~= nil
					and fly:find("CameraType = Enum.CameraType.Custom", 1, true) ~= nil,
				"the camera faces the next ring and hands back on disarm"
			)
			t.expect(
				fly:find("lastCp % S.CHECKPOINTS + 1", 1, true) ~= nil,
				"the leash aims down-tube"
			)
		end
	)
end
