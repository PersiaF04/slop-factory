--!strict
-- Kite Dive's feel (#1167): an FOV push, wind streaks and a wind roar that grow with the fall's
-- speed, all client-only. Reduced motion (Motion.enabled is false) keeps a small FOV push and
-- drops the streaks; the Sound effects setting mutes the roar. The push is a tracked offset on
-- the camera's FieldOfView (added, then taken back), the way CameraFx (#1142) applies its
-- punches, so the two stack instead of fighting. Deps are injected so specs run it under Lune.
local DiveFeel = {}

export type Deps = {
	rbx: any, -- Instance, Color3, Vector2, NumberSequence, NumberRange, ColorSequence
	motion: any, -- env.motion
	fx: any, -- env.fx: particles(emitter, n) emits at most 8, none when gated
	tokens: any, -- shared Theme.base
	camera: () -> any,
	sound: () -> boolean, -- the Sound effects setting
}

DiveFeel.FOV = { push = 18, reduced = 4 } -- degrees added at top speed
DiveFeel.ROAR = "rbxasset://sounds/action_falling.ogg" -- the engine's own falling wind
DiveFeel.STREAK = 0.1 -- seconds between wind streak bursts

function DiveFeel.new(deps: Deps)
	local rbx, self, on: any = deps.rbx, {}, nil

	-- A dive starts on `root`: remember the FOV, hang the roar and the streak emitter on it.
	function self.start(root: any)
		self.stop()
		local roar = rbx.Instance.new("Sound")
		roar.Name, roar.SoundId, roar.Looped, roar.Volume = "DiveRoar", DiveFeel.ROAR, true, 0
		roar.Parent = root
		roar:Play()
		local spot, streaks = rbx.Instance.new("Attachment"), rbx.Instance.new("ParticleEmitter")
		spot.Name, streaks.Name = "DiveStreaks", "Streaks"
		streaks.Enabled, streaks.Rate, streaks.LightEmission = false, 0, 1
		streaks.Color = rbx.ColorSequence.new(rbx.Color3.fromHex(deps.tokens.paper))
		streaks.Size, streaks.Squash = rbx.NumberSequence.new(0.12), rbx.NumberSequence.new(3)
		streaks.Lifetime, streaks.Speed = rbx.NumberRange.new(0.3, 0.5), rbx.NumberRange.new(40, 70)
		streaks.SpreadAngle = rbx.Vector2.new(70, 70)
		streaks.Parent, spot.Parent = spot, root
		on = {
			fov = 0, -- the push this module has added
			cam = deps.camera(),
			roar = roar,
			spot = spot,
			streaks = streaks,
			gust = 0,
		}
	end

	-- Each frame: `f` is the speed as a share of the top speed (0-1); `down` once landed.
	function self.update(dt: number, f: number, down: boolean)
		if not on then
			return
		end
		local push = f * (if deps.motion.enabled() then DiveFeel.FOV.push else DiveFeel.FOV.reduced)
		local cam = deps.camera()
		if cam ~= on.cam then -- a new camera never had this module's push
			on.cam, on.fov = cam, 0
		end
		cam.FieldOfView += push - on.fov
		on.fov = push
		on.roar.Volume = if deps.sound() and not down then 0.15 + 0.6 * f else 0
		on.roar.PlaybackSpeed = 0.85 + 0.4 * f
		on.gust += dt
		if on.gust >= DiveFeel.STREAK and not down then
			on.gust = 0
			deps.fx.particles(on.streaks, math.floor(8 * f))
		end
	end

	function self.stop()
		if on then
			if on.cam == deps.camera() then
				on.cam.FieldOfView -= on.fov
			end
			on.roar:Destroy()
			on.spot:Destroy()
			on = nil
		end
	end
	return self
end

return DiveFeel
