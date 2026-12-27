-- Kite Dive's feel (#1167): the FOV push grows with speed and shrinks under reduced motion, the
-- streaks burst through FxPool (which gates them), the roar follows the Sound setting, and the
-- camera gets its FOV back when the dive ends.
local DiveFeel = require("../templates/simulator/src/client/ui/DiveFeel")
local FakeUi = require("./FakeUi")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(full: boolean, sound: boolean)
	local rbx, made, instance = FakeUi.world()
	local camera, bursts = { FieldOfView = 70 }, {}
	local feel = DiveFeel.new({
		rbx = rbx,
		motion = {
			enabled = function()
				return full
			end,
		},
		fx = {
			particles = function(emitter, n)
				table.insert(bursts, { emitter, n })
				return n
			end,
		},
		tokens = Theme.base,
		camera = function()
			return camera
		end,
		sound = function()
			return sound
		end,
	})
	return feel, camera, bursts, made, instance("Part")
end

return function(t)
	t.test("the FOV push grows with speed, and reduced motion tones it down", function()
		local feel, camera = rig(true, true)
		feel.update(1 / 60, 1, false)
		t.expect(camera.FieldOfView == 70, "nothing before a dive starts")
		feel.start(({ FakeUi.world() })[3]("Part"))
		feel.update(1 / 60, 0.5, false)
		t.expect(camera.FieldOfView == 70 + DiveFeel.FOV.push / 2, "half speed, half push")
		camera.FieldOfView += 4 -- another owner's punch (CameraFx) on top
		feel.update(1 / 60, 1, false)
		t.expect(camera.FieldOfView == 74 + DiveFeel.FOV.push, "the two offsets stack")
		feel.stop()
		t.expect(camera.FieldOfView == 74, "only its own push is taken back")
		camera.FieldOfView = 70
		local calm, still = rig(false, true)
		calm.start({})
		calm.update(1 / 60, 1, false)
		t.expect(still.FieldOfView == 70 + DiveFeel.FOV.reduced, "reduced motion: a small push")
		t.expect(DiveFeel.FOV.reduced < DiveFeel.FOV.push / 3, "well under the full push")
	end)

	t.test("streaks burst every STREAK seconds through FxPool, scaled by speed", function()
		local feel, _, bursts, made, root = rig(true, true)
		feel.start(root)
		for _ = 1, 12 do
			feel.update(1 / 60, 1, false)
		end
		t.expect(#bursts == 1 and bursts[1][2] == 8, "one full burst per 0.1 s")
		t.expect(bursts[1][1] == FakeUi.all(made, "ParticleEmitter")[1], "on the dive's emitter")
		for _ = 1, 12 do
			feel.update(1 / 60, 1, true)
		end
		t.expect(#bursts == 1, "none once landed")
	end)

	t.test(
		"the roar plays, louder with speed, silent with Sound off, and all goes at the end",
		function()
			local feel, camera, _, made, root = rig(true, true)
			feel.start(root)
			local roar = FakeUi.all(made, "Sound")[1]
			t.expect(
				roar and roar.Looped and roar.played == 1 and roar.Parent == root,
				"on the root"
			)
			feel.update(1 / 60, 0.2, false)
			local soft = roar.Volume
			feel.update(1 / 60, 1, false)
			t.expect(roar.Volume > soft and roar.PlaybackSpeed > 1, "louder and higher when fast")
			feel.stop()
			t.expect(camera.FieldOfView == 70 and roar.destroyed, "FOV back, roar gone")
			local muted, _, _, quiet, at = rig(true, false)
			muted.start(at)
			muted.update(1 / 60, 1, false)
			t.expect(FakeUi.all(quiet, "Sound")[1].Volume == 0, "the Sound setting mutes it")
		end
	)
end
