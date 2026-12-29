--!strict
-- RaceFly (#1756 R2, #1862, #1902 R8-R9): the rail mover — while a race runs, the
-- UNANCHORED character (its physics client-owned, so the flight replicates) rides the
-- tube at RaceTrack.SPEED x the RaceSpeed attribute: u advances along the spline and
-- input slides a 2D offset in the tube's cross-section, clamped inside the wall, so
-- the racer can never leave the rail. The end puts them back on the pad; the server
-- owns every pass and bounds the reported path.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local RaceFly = {}

-- The rail's feel (#1902 R9): input slides the cross-section offset at SLIDE x the
-- tube radius per second, walled at OFF_MAX x radius; BANK rolls the rig into the
-- slide; a swipe nudges the offset by SWIPE x radius.
RaceFly.SLIDE, RaceFly.OFF_MAX, RaceFly.BANK = 1.2, 0.9, 0.35
RaceFly.SWIPE, RaceFly.DEADZONE = 0.35, 0.15

function RaceFly.mount(_env: any, remotes: any, pad: BasePart)
	local S = require(ReplicatedStorage.Simulator.RaceTrack)
	local RaceTracks = require(ReplicatedStorage.Simulator.RaceTracks)
	local Actions = require(ReplicatedStorage.Framework.device.Actions)
	local player = Players.LocalPlayer
	-- The world's tube: the server's transform of the track's spline points into Vector3s.
	local track: { Vector3 } = {}
	-- RaceTrack.origin: the one transform the server, the course and this share (#1902).
	local origin = S.origin(pad, CFrame)
	for i, p in RaceTracks[1].points do
		track[i] = origin * Vector3.new(p.x, p.y, p.z)
	end
	local armed, live, wantArm = false, false, false
	-- While armed the tube ride crosses altitude bands — ZoneTransition's position read
	-- yields nil so no zone card plays mid-run (#1902 round 4).
	_env.raceFlying = function()
		return armed
	end
	-- The rail's state (#1902 R9): `u` is the spline parameter, `ox`/`oy` the offset in
	-- the tube's cross-section (right/up studs). Everything derives from the spline,
	-- so a new course's control points need no porting.
	local u, ox, oy = 0, 0, 0
	local held = { left = 0, right = 0, up = 0, down = 0 }
	local stickX, stickY = 0, 0 -- the gamepad's left stick, analog
	local trackP = table.clone(RaceTracks[1])
	trackP.points = {}
	for i, w in track do
		trackP.points[i] = { x = w.X, y = w.Y, z = w.Z }
	end
	local cps: { Vector3 } = {}
	for k = 1, S.CHECKPOINTS do
		local c = S.ring(RaceTracks[1], k)
		cps[k] = origin * Vector3.new(c.x, c.y, c.z)
	end
	local nextI = 1 -- the ring the camera faces (#1902 R7)
	local lapLen = S.length(trackP)
	local slide = RaceFly.SLIDE * trackP.radius
	local maxOff = trackP.radius * RaceFly.OFF_MAX
	-- Park at the mouth — set at arm and re-asserted on the first racing sync, so a
	-- late arm or mid-count respawn can't strand the run off the line (#1902 R5).
	local function park()
		u, ox, oy, stickX, stickY = 0, 0, 0, 0, 0
	end
	local function rootPart(): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart
	end
	local STEER = {
		{
			name = "RaceFlyLeft",
			keys = { Enum.KeyCode.A, Enum.KeyCode.Left }, -- device-check: ignore (gamepad steers on this row's DPad bind)
			pad = { Enum.KeyCode.DPadLeft },
			field = "left",
		},
		{
			name = "RaceFlyRight",
			keys = { Enum.KeyCode.D, Enum.KeyCode.Right }, -- device-check: ignore (gamepad steers on this row's DPad bind)
			pad = { Enum.KeyCode.DPadRight },
			field = "right",
		},
		{
			name = "RaceFlyUp",
			keys = { Enum.KeyCode.W, Enum.KeyCode.Up }, -- device-check: ignore (gamepad steers on this row's DPad bind)
			pad = { Enum.KeyCode.DPadUp },
			field = "up",
		},
		{
			name = "RaceFlyDown",
			keys = { Enum.KeyCode.S, Enum.KeyCode.Down }, -- device-check: ignore (gamepad steers on this row's DPad bind)
			pad = { Enum.KeyCode.DPadDown },
			field = "down",
		},
	}
	-- Bound only for the run: a bound action sinks its keys, so binding for good took
	-- WASD and the arrows from walking everywhere else.
	local function steer(on: boolean)
		for _, b in STEER do
			if on then
				Actions.bind(ContextActionService, b.name, {
					title = "Steer",
					keyboard = b.keys,
					gamepad = b.pad,
					menu = true, -- the touch device steers with a swipe
				}, function(state)
					held[b.field] = if state == Enum.UserInputState.Begin then 1 else 0
				end)
			else
				Actions.unbind(ContextActionService, b.name)
				held[b.field] = 0
			end
		end
	end
	-- Arm only once the character AND the camera exist (#1902 round 5): a count sync can
	-- land while the rig is still streaming, and arming then parks a ghost. wantArm makes
	-- the frame loop retry every frame until both are ready.
	local function arm()
		if armed then
			return
		end
		local root = rootPart()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and workspace.CurrentCamera then
			-- Unanchored on purpose (#1902 R8): an anchored part's client moves never
			-- replicate — every real racer read parked at the plaza.
			humanoid.PlatformStand = true -- the kite carries you; the humanoid doesn't walk
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			armed = true
			park()
			steer(true)
		else
			wantArm = true
		end
	end
	local function disarm()
		wantArm = false
		if not armed then
			return
		end
		armed, live = false, false
		steer(false)
		local root, character = rootPart(), player.Character
		if root and character then
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.PlatformStand = false
			end
			character:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
		end
		local cam = workspace.CurrentCamera -- hand the camera back to the follow rig
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = character and character:FindFirstChildOfClass("Humanoid")
		end
	end
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		if state.phase == "count" or state.phase == "racing" then
			arm()
			-- The first racing sync re-asserts the park: a late arm or a mid-count
			-- respawn can't strand the run starting off the line (#1902 round 5).
			if state.phase == "racing" and not live then
				park()
			end
			live = state.phase == "racing" -- frozen at the line until the flag drops
			nextI = math.clamp(state.next or 1, 1, S.CHECKPOINTS)
		else
			disarm()
		end
	end)
	UserInputService.TouchSwipe:Connect(function(direction)
		if not armed then
			return
		end
		-- A swipe nudges the cross-section offset (the rail clamps it to the wall).
		local n = RaceFly.SWIPE * trackP.radius
		if direction == Enum.SwipeDirection.Left then
			ox -= n
		elseif direction == Enum.SwipeDirection.Right then
			ox += n
		elseif direction == Enum.SwipeDirection.Up then
			oy += n
		else
			oy -= n
		end
		ox, oy = S.clampOff(ox, oy, maxOff)
	end)
	-- The pad's left stick is analog (continuous, not an action): DPad binds cover the
	-- digital gamepad path; this only feeds the offset's velocity (DefencePlacement
	-- reads InputChanged the same way).
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if io.KeyCode == Enum.KeyCode.Thumbstick1 then -- device-check: ignore (the gamepad stick)
			stickX = if math.abs(io.Position.X) > RaceFly.DEADZONE then io.Position.X else 0
			stickY = if math.abs(io.Position.Y) > RaceFly.DEADZONE then io.Position.Y else 0
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if wantArm then
			arm() -- the rig or camera may have streamed in since the count sync (#1902 R5)
		end
		local root, character = rootPart(), player.Character
		if armed and root and character then
			local speed = S.SPEED * (player:GetAttribute("RaceSpeed") or 1)
			-- Keys and the stick are the offset's velocity; combined inputs cap at the
			-- slide rate so diagonals don't outrun it.
			local ix = held.right - held.left + stickX
			local iy = held.up - held.down + stickY
			local il = math.sqrt(ix * ix + iy * iy)
			if il > 1 then
				ix, iy = ix / il, iy / il
			end
			if live then -- frozen at the line until the flag drops
				u = S.advance(u, speed, dt, lapLen)
				ox, oy = S.clampOff(ox + ix * slide * dt, oy + iy * slide * dt, maxOff)
			end
			local f = S.frame(trackP, u)
			local right = Vector3.new(f.right.x, f.right.y, f.right.z)
			local up = Vector3.new(f.up.x, f.up.y, f.up.z)
			local d = Vector3.new(f.tan.x, f.tan.y, f.tan.z)
			local at = Vector3.new(f.at.x, f.at.y, f.at.z) + right * ox + up * oy
			-- Face the tangent, rolled a touch into the slide; velocity matches the
			-- path so the client-owned sim replicates it.
			character:PivotTo(CFrame.lookAt(at, at + d) * CFrame.Angles(0, 0, -ix * RaceFly.BANK))
			root.AssemblyAngularVelocity = Vector3.zero
			root.AssemblyLinearVelocity = if live
				then d * speed + right * (ix * slide) + up * (iy * slide)
				else Vector3.zero
			-- The camera frames the NEXT ring (#1902 R7): Scriptable while armed,
			-- behind the racer looking at the checkpoint ahead; the follow rig
			-- takes it back on disarm.
			local cam = workspace.CurrentCamera
			if cam then
				if cam.CameraType ~= Enum.CameraType.Scriptable then
					cam.CameraType = Enum.CameraType.Scriptable
				end
				cam.CFrame = CFrame.lookAt(at - d * 9 + Vector3.new(0, 4, 0), cps[nextI])
			end
		end
	end)
end

return RaceFly
