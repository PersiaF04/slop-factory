--!strict
-- WindMotes (#1143, change 12 of #1131): ambient wind motes, a few pale specks drifting past
-- the player on the prevailing wind, denser and faster as the pull streak and passing gusts
-- blow (shared/KiteString: at most 8 a second). One invisible, non-colliding box upwind of the
-- camera's focus emits them, so they cross the view. Drawn locally, never sent; juice only, so
-- they stop under reduced motion and Effects: Lite (Motion) and on low-end devices.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local KiteString = require(Simulator.KiteString)
local Gust = require(Simulator.Gust)
local Tokens = require(Simulator.Theme)

local WindMotes = {}

local WIND = Vector3.new(1, 0, 0.35).Unit -- the prevailing wind, the same in every place
local BOX = Vector3.new(24, 20, 70) -- deep along the wind, wide across it
local UPWIND = 22 -- studs from the focus to the box's centre, so motes drift through the view

local function key(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

function WindMotes.mount(motion: any, Device: any)
	local me = Players.LocalPlayer
	local box = Instance.new("Part")
	box.Name, box.Size, box.Transparency, box.CastShadow = "WindMotes", BOX, 1, false
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = true, false, false, false
	local motes = Instance.new("ParticleEmitter")
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.EmissionDirection = Enum.NormalId.Right -- the box's X axis points down the wind
	motes.Orientation = Enum.ParticleOrientation.VelocityParallel -- a streak, not a dot
	motes.Lifetime, motes.Rate, motes.SpreadAngle = NumberRange.new(3, 5), 0, Vector2.new(8, 4)
	motes.Size = NumberSequence.new({ key(0, 0), key(0.2, 0.16), key(0.8, 0.12), key(1, 0) })
	motes.Transparency =
		NumberSequence.new({ key(0, 1), key(0.25, 0.4), key(0.75, 0.55), key(1, 1) })
	motes.Squash = NumberSequence.new(-1.5) -- stretched along the way it flies
	motes.Color =
		ColorSequence.new(Color3.fromHex(Tokens.base.chalk), Color3.fromHex(Tokens.base.sky))
	motes.LightEmission, motes.Enabled = 0.4, false
	motes.Parent = box
	box.Parent = workspace

	local fps, rate = 60, -1
	RunService.PreRender:Connect(function(dt: number)
		fps += (1 / math.max(dt, 1e-3) - fps) * 0.05
		local on = motion.enabled() and not Device.read(fps).lowEnd
		local seed = workspace:GetAttribute("GustSeed") :: number?
		local ribbon = if on and seed then Gust.ribbon(workspace:GetServerTimeNow(), seed) else nil
		local wind = KiteString.wind(me:GetAttribute("GustCombo") :: number?, ribbon)
		local m = KiteString.motes(wind, on, rate)
		if m.clear then
			motes:Clear() -- reduced motion or Lite stops them now, not five seconds on
		end
		if m.rate ~= rate then
			rate, motes.Rate, motes.Enabled = m.rate, m.rate, m.rate > 0
		end
		local camera = workspace.CurrentCamera
		if m.rate > 0 and camera then
			local focus = camera.Focus.Position
			motes.Speed = NumberRange.new(m.speed * 0.8, m.speed)
			box.CFrame = CFrame.fromMatrix(focus - WIND * UPWIND, WIND, Vector3.yAxis)
		end
	end)
end

return WindMotes
