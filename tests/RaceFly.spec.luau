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
		t.expect(fly:find("Anchored = false", 1, true) ~= nil, "unanchored so the ride replicates")
		t.expect(fly:find("PlatformStand = true", 1, true) ~= nil, "the kite carries you")
		t.expect(
			fly:find("AssemblyLinearVelocity", 1, true) ~= nil
				and fly:find("AssemblyAngularVelocity", 1, true) ~= nil,
			"physics reports the ride to the server"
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
					and fly:find("S.leashed", 1, true) ~= nil
					and fly:find(".radius * 2", 1, true) ~= nil,
				"the leash trips past 2 radii for 1.5 s"
			)
			t.expect(
				fly:find("S.nearestU", 1, true) ~= nil
					and fly:find("S.blend", 1, true) ~= nil
					and fly:find("RaceFly.ASSIST", 1, true) ~= nil,
				"the assist bends toward the tube ahead"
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
