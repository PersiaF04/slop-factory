--!strict
-- KiteWorld (#1143, change 12 of #1131): the kite string and tail streamer, drawn locally and
-- never sent. A Beam from the flyer's `KiteGrip` (hand) to the `Knot` on their kite Model (a
-- `Flyer` UserId attribute; Kite Rush's PlayerKites builds it) sags in a calm and pulls taut in
-- a strong wind (shared/KiteString); `tug` (the tap lane, #1137) snaps the local string taut;
-- the `TailTip` part streams a short Trail. The string always draws; the gust swell, the tug and
-- the streamer are juice, off under reduced motion, Effects: Lite and on low end. Mounted first
-- in init.client so the AFK and dune places string their kites too; the main place hands over
-- its Motion gate with `use`.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local KiteString = require(Simulator.KiteString)
local Gust = require(Simulator.Gust)
local Tokens = require(Simulator.Theme)

local KiteWorld = {}

local DOWN = Vector3.new(0, -1, 0)
-- A cubic Bezier's middle sits 3/4 of the way out to its two equal handles.
local HANDLE = 1 / 0.75

type Kite = {
	flyer: Player,
	beam: Beam,
	from: Attachment,
	to: Attachment,
	trail: Trail?,
	wind: number?, -- eased toward the reading, so a streak's jump or break never pops the sag
	drawn: boolean?, -- shaped at least once
}

-- The tail's Trail: a short paper streamer across the tail tip's width.
local function streamer(tip: BasePart): Trail
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	local half = math.max(tip.Size.X, 0.4) / 2
	a0.Name, a0.Position = "StreamerA", Vector3.new(-half, 0, 0)
	a1.Name, a1.Position = "StreamerB", Vector3.new(half, 0, 0)
	local trail = Instance.new("Trail")
	trail.Name, trail.Attachment0, trail.Attachment1 = "TailStreamer", a0, a1
	trail.Lifetime, trail.MinLength = KiteString.TUNING.trail, 0.1
	trail.FaceCamera, trail.LightEmission = true, 0.2
	trail.Color =
		ColorSequence.new(Color3.fromHex(Tokens.base.paper), Color3.fromHex(Tokens.base.sky))
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.Enabled = false -- the first frame turns it on when juice allows
	a0.Parent, a1.Parent, trail.Parent = tip, tip, tip
	return trail
end

-- Until `use` hands over Motion, only the OS reduced-motion setting gates the juice.
local gate: any = {
	enabled = function(): boolean
		return not GuiService.ReducedMotionEnabled
	end,
}
local held = 0 -- the local player's tug, springing back to 0
local lowEnd = false -- Device.read on mount's smoothed frame rate: juice drops below 40 FPS
local spring: any = nil

function KiteWorld.mount(Device: any)
	local me = Players.LocalPlayer
	local kites: { [Model]: Kite } = {}
	local fps = 60

	local function bind(child: Instance)
		if not child:IsA("Model") or kites[child :: Model] then
			return
		end
		local model = child :: Model
		local flyer = Players:GetPlayerByUserId(model:GetAttribute("Flyer") or 0)
		local character = flyer and flyer.Character
		local grip = character and character:FindFirstChild("KiteGrip", true)
		local knot = model:FindFirstChild("Knot", true)
		if not (flyer and grip and knot and grip:IsA("Attachment") and knot:IsA("Attachment")) then
			return
		end
		local from, to = grip :: Attachment, knot :: Attachment
		local beam = Instance.new("Beam")
		beam.Name, beam.Attachment0, beam.Attachment1 = "KiteString", from, to
		beam.FaceCamera, beam.Segments, beam.LightEmission = true, 12, 0.3
		beam.Color = ColorSequence.new(Color3.fromHex(Tokens.base.paper))
		beam.Parent = model -- goes with the kite when it is re-dressed or removed
		local tip = model:FindFirstChild("TailTip")
		kites[model] = {
			flyer = flyer,
			beam = beam,
			from = from,
			to = to,
			trail = if tip and tip:IsA("BasePart") then streamer(tip) else nil,
		}
	end
	workspace.ChildAdded:Connect(bind)
	for _, child in workspace:GetChildren() do
		bind(child)
	end

	RunService.PreRender:Connect(function(dt: number)
		fps += (1 / math.max(dt, 1e-3) - fps) * 0.05
		lowEnd = Device.read(fps).lowEnd
		local juice = gate.enabled() and not lowEnd
		local seed = workspace:GetAttribute("GustSeed")
		local ribbon = if juice and seed
			then Gust.ribbon(workspace:GetServerTimeNow(), seed)
			else nil
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for model, kite in kites do
			if not (model.Parent and kite.from.Parent and kite.to.Parent) then
				kites[model] = nil -- re-dressed, respawned or gone; ChildAdded binds the next
				continue
			end
			local a, b = kite.from.WorldPosition, kite.to.WorldPosition
			local frame =
				KiteString.frame(juice, kite.flyer == me, (a - eye).Magnitude, kite.drawn == true)
			if kite.trail and kite.trail.Enabled ~= frame.streamer then
				kite.trail.Enabled = frame.streamer
			end
			if not frame.update then
				continue
			end
			local goal = KiteString.wind(kite.flyer:GetAttribute("GustCombo") :: number?, ribbon)
			local wind = if juice and kite.wind
				then kite.wind + (goal - kite.wind) * math.min(dt * KiteString.TUNING.follow, 1)
				else goal
			kite.wind, kite.drawn = wind, true
			local shape =
				KiteString.shape(wind, if frame.tugged then held else 0, (b - a).Magnitude)
			kite.from.WorldAxis, kite.to.WorldAxis = DOWN, DOWN -- both handles hang below
			kite.beam.CurveSize0, kite.beam.CurveSize1 = shape.sag * HANDLE, -shape.sag * HANDLE
			kite.beam.Width0, kite.beam.Width1 = shape.width, shape.width
		end
	end)
end

-- False under the Motion gate (reduced motion, the player's setting, Effects: Lite) and on a
-- low frame rate: Kite Rush's PlayerKites holds the sail's flutter and the tail's wave still
-- (#1217) and stops rebirth sparkles. The low-FPS check covers the AFK and dune places, whose
-- own gates never sample the frame rate (#1569).
function KiteWorld.juice(): boolean
	return gate.enabled() and not lowEnd
end

-- The main place's Motion gate (reduced motion, the player's setting, Effects: Lite) and the
-- tug the tap lane (#1137) calls: 0..1, the string snaps taut, then springs back.
function KiteWorld.use(motion: any): { tug: (strength: number) -> () }
	gate = motion
	spring = motion.spring(0, function(x: number)
		held = x
	end)
	return {
		tug = function(strength: number)
			held = KiteString.tug(held, strength)
			spring.snap(held)
			spring.set(0)
		end,
	}
end

-- The local string's tug now, 0..1: CharacterPose's pull (#1217).
function KiteWorld.held(): number
	return held
end

return KiteWorld
