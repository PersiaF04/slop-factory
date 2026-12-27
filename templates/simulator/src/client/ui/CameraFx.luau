--!strict
-- CameraFx (#1142, change 11 of #1131): the ONE owner of camera juice, so lanes never fight
-- over the camera. `env.camera.punch(4)` widens the FOV 4 degrees, easing back over
-- Motion.WORLD.punch. One render step, bound after the camera scripts (Camera + 1), offsets
-- what they just set and unbinds once settled; Motion's gate (reduced motion, Lite) skips it.
local Motion = require("./Motion")

local CameraFx = {}

CameraFx.NAME = "SimulatorCameraFx"
CameraFx.MAX_PUNCH = 10 -- degrees: stacked punches never widen past this

export type Env = {
	motion: any, -- the client's Motion
	camera: () -> any?, -- workspace.CurrentCamera, read each frame (it can be replaced)
	bind: (name: string, fn: (dt: number) -> ()) -> (), -- BindToRenderStep at Camera + 1
	unbind: (name: string) -> (),
}

-- 1 easing to 0 over `time`, quad out: most of the kick is in the first frames.
function CameraFx.decay(age: number, time: number): number
	local t = if time > 0 then math.clamp(age / time, 0, 1) else 1
	return (1 - t) * (1 - t)
end

function CameraFx.new(env: Env)
	local punch = { size = 0, age = 0, time = 0 }
	local bound = false
	-- What this module last added, so the next frame starts from the camera's own FOV.
	local cam, fov = nil :: any, 0

	local function undo()
		if cam then
			cam.FieldOfView -= fov
		end
		cam, fov = nil, 0
	end

	local function stop()
		undo()
		punch.size = 0
		if bound then
			bound = false
			env.unbind(CameraFx.NAME)
		end
	end

	local function step(dt: number)
		if not env.motion.enabled() then -- the gate closed mid-effect: settle now
			return stop()
		end
		punch.age += dt
		local wide = punch.size * CameraFx.decay(punch.age, punch.time)
		if wide <= 0 then
			return stop()
		end
		local now = env.camera()
		if now ~= cam then -- a new camera: the old one keeps none of this module's offsets
			undo()
		end
		cam = now
		if not cam then
			return
		end
		cam.FieldOfView += wide - fov
		fov = wide
	end

	local function start(effect: any, size: number, cap: number, preset: string)
		if not env.motion.enabled() or size <= 0 then
			return
		end
		local left = effect.size * CameraFx.decay(effect.age, effect.time)
		effect.size, effect.age = math.min(left + size, cap), 0
		effect.time = Motion.WORLD[preset].time
		if not bound then
			bound = true
			env.bind(CameraFx.NAME, step)
		end
	end

	local fx = {}
	-- Widen the field of view by `degrees`, easing back; stacks up to MAX_PUNCH.
	function fx.punch(degrees: number)
		start(punch, degrees, CameraFx.MAX_PUNCH, "punch")
	end
	-- Drop every effect and hand the camera back as it was.
	fx.stop = stop
	return table.freeze(fx)
end

return table.freeze(CameraFx)
