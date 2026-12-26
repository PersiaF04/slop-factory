--!strict
-- Skit runner (#982 part 4): plays one shot inside Studio or a Luau Execution task.
-- A shot is { track = viseme frames, audio = rbxassetid, camera = "close"|...,
-- gesture = pose name, seconds = duration }: the runner drives the rig's dynamic-head
-- FaceControls in time with the audio, poses the body and sets the scripted camera.
-- Pure helpers (faceAt, camera offset) stay number-only so the lune spec can test them;
-- services are fetched inside play() so requiring the module doesn't need a game.
local Runner = {}

-- Camera framing per shot size: studs back from the head's look axis and studs up.
Runner.CAMERA = {
	close = { back = 4, up = 0.4 },
	medium = { back = 8, up = 0.8 },
	wide = { back = 20, up = 3 },
	aerial = { back = 30, up = 15 },
}

-- Gesture poses: Motor6D names -> a CFrame.Angles rotation. Small and readable; the
-- hijack chaos lives in the edit, not the body.
Runner.POSES = {
	idle = {},
	point = { RightShoulder = { 0, 0, -1.4 }, RightElbow = { 0, 0, -0.2 } },
	panic = { LeftShoulder = { 0, 0, 2.6 }, RightShoulder = { 0, 0, -2.6 } },
	swirl = { LeftShoulder = { 0, 0, 1.2 }, RightShoulder = { 0, 0, -1.2 } },
	laugh = { LeftShoulder = { 0, 0, 0.6 }, RightShoulder = { 0, 0, -0.6 } },
	walk = { LeftShoulder = { 0, 0, 0.3 }, RightShoulder = { 0, 0, -0.3 } },
	glide = { LeftShoulder = { 0, 0, 1.5 }, RightShoulder = { 0, 0, -1.5 } },
}

-- The face's controls at time t: later frames overwrite earlier ones (step hold —
-- phonemes snap, matching the record).
function Runner.faceAt(track: { any }, t: number): { [string]: number }
	local face = {}
	for _, f in track do
		if f.t > t then
			break
		end
		for k, v in f.face do
			face[k] = v
		end
	end
	return face
end

-- Camera offsets for a shot size, falling back to `medium`.
function Runner.framing(camera: string): (number, number)
	local f = Runner.CAMERA[camera] or Runner.CAMERA.medium
	return f.back, f.up
end

-- Drive FaceControls + audio + gesture + camera for `shot.seconds` on `rig`
-- (an R15 model with a dynamic head). Returns after the shot ends.
function Runner.play(rig: any, shot: any)
	local RunService = game:GetService("RunService")
	local TweenService = game:GetService("TweenService")
	local head = rig:FindFirstChild("Head")
	local controls = head and head:FindFirstChildWhichIsA("FaceControls")
	local root = rig:FindFirstChild("HumanoidRootPart") or rig.PrimaryPart
	local sound = Instance.new("Sound")
	sound.SoundId = shot.audio or ""
	sound.Parent = head or root

	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local back, up = Runner.framing(shot.camera)
	local look = (head and head.CFrame or root.CFrame)
	camera.CFrame = look * CFrame.new(0, up, back) * CFrame.Angles(0, math.pi, 0)
	camera.CFrame = CFrame.new(camera.CFrame.Position, look.Position)

	for name, pose in Runner.POSES[shot.gesture or "idle"] do
		local joint = rig:FindFirstChild(name, true)
		if joint and joint:IsA("Motor6D") then
			TweenService:Create(
				joint,
				TweenInfo.new(0.4),
				{ Transform = joint.Transform * CFrame.Angles(pose[1], pose[2], pose[3]) }
			):Play()
		end
	end

	sound:Play()
	local started = os.clock()
	local seconds = shot.seconds or 2
	while os.clock() - started < seconds do
		RunService.Heartbeat:Wait()
		if controls then
			local at = sound.IsPlaying and sound.TimePosition or (os.clock() - started)
			for k, v in Runner.faceAt(shot.track or {}, at) do
				controls[k] = v
			end
		end
	end
	if controls then
		for k in Runner.faceAt(shot.track or {}, seconds) do
			controls[k] = 0 -- rest the face when the line ends
		end
	end
	return true
end

return Runner
