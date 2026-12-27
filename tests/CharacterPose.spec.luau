-- CharacterPose (#1217): the flyers' character states, their blend and their joint offsets.
local CharacterPose = require("../templates/simulator/src/shared/CharacterPose")

return function(t)
	local k = CharacterPose.TUNING
	local function input(over: { [string]: any }): any
		local i = {
			kite = true,
			grounded = true,
			slowFall = 0,
			sinceFlare = 99,
			sinceCheer = 99,
			tug = 0,
		}
		for key, v in over do
			i[key] = v
		end
		return i
	end

	t.test("each state wins in its moment, celebrate first", function()
		t.expect(CharacterPose.pick(input({})) == "hold", "a kite out holds")
		t.expect(CharacterPose.pick(input({ kite = false })) == nil, "no kite, no pose")
		t.expect(CharacterPose.pick(input({ tug = 0.5 })) == "pull")
		t.expect(CharacterPose.pick(input({ tug = k.pull / 2 })) == "hold", "a breath of tug")
		local air = input({ grounded = false, slowFall = k.glideAfter })
		t.expect(CharacterPose.pick(air) == "glide")
		local fall = input({ grounded = false, slowFall = k.glideAfter / 2, tug = 1 })
		t.expect(CharacterPose.pick(fall) == "pull", "a plain fall is no glide")
		t.expect(CharacterPose.pick(input({ sinceFlare = 0.1 })) == "flare")
		t.expect(CharacterPose.pick(input({ sinceFlare = k.flare })) == "hold", "the flare ends")
		t.expect(CharacterPose.pick(input({ sinceCheer = 0.2, kite = false })) == "celebrate")
		t.expect(CharacterPose.pick(input({ sinceCheer = 0.2, sinceFlare = 0 })) == "celebrate")
	end)

	t.test("weights ease toward the state, and snap when gated", function()
		local w = CharacterPose.blend({}, "glide", 1 / 60)
		t.expect(w.glide > 0 and w.glide < 0.2 and w.hold == 0, "a frame eases a little")
		for _ = 1, 120 do
			w = CharacterPose.blend(w, "glide", 1 / 60)
		end
		t.expect(w.glide > 0.99, "two seconds settle it")
		w = CharacterPose.blend(w, "flare", 1 / 60)
		local sum = 0
		for _, v in w do
			sum += v
		end
		t.expect(math.abs(sum - 1) < 1e-6, "a blend, never a stack")
		local snapped = CharacterPose.blend(w, "hold", 1 / 60, true)
		t.expect(snapped.hold == 1 and snapped.glide == 0, "gated: a snap")
		local none = CharacterPose.blend(snapped, nil, 10)
		t.expect(none.hold == 0, "no state lets every pose go")
	end)

	t.test("offsets blend the rows and only touch R15 joints", function()
		local x, y, z = CharacterPose.offset({ hold = 1 }, "RightShoulder")
		local row = CharacterPose.POSES.hold.RightShoulder
		t.expect(
			math.abs(x - math.rad(row[1])) < 1e-9
				and y == 0
				and math.abs(z - math.rad(row[3])) < 1e-9
		)
		local hx = CharacterPose.offset({ hold = 0.5 }, "RightShoulder")
		t.expect(math.abs(hx - x / 2) < 1e-9, "half the weight, half the angle")
		local lx = CharacterPose.offset({ hold = 1 }, "LeftShoulder")
		t.expect(lx == 0, "hold leaves the other arm to the walk")
		for state, pose in CharacterPose.POSES do
			t.expect(table.find(CharacterPose.STATES, state) ~= nil, `{state} is a state`)
			for joint, angles in pose do
				t.expect(table.find(CharacterPose.JOINTS, joint) ~= nil, `{state}.{joint}`)
				for _, a in angles do
					t.expect(math.abs(a) <= 180, `{state}.{joint} stays a turn`)
				end
			end
		end
	end)

	t.test("the glide flies the body flat under the kite, on either joint class", function()
		local glide = CharacterPose.POSES.glide
		t.expect(glide.Root[1] <= -60, "the body lies along the glide, not upright (Persia, 12-27)")
		t.expect(glide.Neck[1] >= 30, "the head lifts to look ahead")
		t.expect(glide.RightKnee and glide.LeftKnee, "the legs trail")
		local client =
			require("@lune/fs").readFile("templates/simulator/src/client/CharacterPose.luau")
		t.expect(
			string.find(client, 'IsA("AnimationConstraint")', 1, true) ~= nil,
			"R15 avatars spawn with AnimationConstraint joints; a Motor6D-only bind posed nobody"
		)
		t.expect(
			string.find(client, "EvaluationThrottled", 1, true) ~= nil,
			"skips throttled Animators"
		)
	end)
end
