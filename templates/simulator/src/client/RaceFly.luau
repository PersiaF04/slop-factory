--!strict
-- RaceFly (#1756 R2, #1862): the free-flight mover — while a race counts down and runs,
-- the anchored character flies the tube at RaceTrack.SPEED times the server's RaceSpeed
-- attribute, steered by held steer binds (yaw left/right, pitch up/down) or a phone
-- swipe's nudge. Arming parks the character at the tube's mouth aimed past checkpoint 1;
-- the end un-anchors it back on the pad. The server still owns every checkpoint pass.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local RaceFly = {}

RaceFly.YAW, RaceFly.PITCH, RaceFly.PITCH_MAX = 1.5, 1.0, 0.9 -- rad/s turn rates, pitch clamp
RaceFly.SWIPE_YAW, RaceFly.SWIPE_PITCH = 0.45, 0.3 -- a swipe nudges the heading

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
	local yaw, pitch = 0, 0
	local pos: Vector3?, base: CFrame? = nil, nil
	local held = { left = 0, right = 0, up = 0, down = 0 }
	-- The leash (#1902 round 5): world-space spline points for offSpline, and the
	-- checkpoint spots a tripped leash returns to (the sync's `next` says which is last).
	local trackP = table.clone(RaceTracks[1])
	trackP.points = {}
	local cps: { Vector3 } = {}
	for i, w in track do
		trackP.points[i] = { x = w.X, y = w.Y, z = w.Z }
	end
	for k = 1, S.CHECKPOINTS do
		local c = S.checkpoint(RaceTracks[1], k)
		cps[k] = origin * Vector3.new(c.x, c.y, c.z)
	end
	local offFor, lastCp = 0, 1
	local nextI = 1 -- the ring the camera faces (#1902 R7)
	-- Park at the mouth aimed past ring 1 — set at arm and re-asserted on the first
	-- racing sync, so nothing that moved pos during the count strands the run (#1902 R5).
	local function park()
		pos, base = track[1], CFrame.lookAt(track[1], track[2])
		yaw, pitch, offFor = 0, 0, 0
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
		if root and workspace.CurrentCamera then
			root.Anchored = true -- lock before the calls below; the kite carries you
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
			root.Anchored = false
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
			lastCp = math.max((state.next or 2) - 1, 1) -- `next` is the ring to pass
			nextI = math.clamp(state.next or 1, 1, S.CHECKPOINTS)
		else
			disarm()
		end
	end)
	UserInputService.TouchSwipe:Connect(function(direction)
		if not armed then
			return
		end
		if direction == Enum.SwipeDirection.Left then
			yaw += RaceFly.SWIPE_YAW
		elseif direction == Enum.SwipeDirection.Right then
			yaw -= RaceFly.SWIPE_YAW
		elseif direction == Enum.SwipeDirection.Up then
			pitch += RaceFly.SWIPE_PITCH
		else
			pitch -= RaceFly.SWIPE_PITCH
		end
		pitch = math.clamp(pitch, -RaceFly.PITCH_MAX, RaceFly.PITCH_MAX)
	end)
	RunService.RenderStepped:Connect(function(dt)
		if wantArm then
			arm() -- the rig or camera may have streamed in since the count sync (#1902 R5)
		end
		local root, character = rootPart(), player.Character
		if armed and root and character and pos and base then
			-- Bind the guarded values to locals: a call below would drop the guard's type.
			local at, face, anchor, rig = pos, base, root, character
			yaw += (held.left - held.right) * RaceFly.YAW * dt
			pitch = math.clamp(
				pitch + (held.up - held.down) * RaceFly.PITCH * dt,
				-RaceFly.PITCH_MAX,
				RaceFly.PITCH_MAX
			)
			local d = (face * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)).LookVector
			if live then
				at += d * S.SPEED * (player:GetAttribute("RaceSpeed") or 1) * dt
				pos = at
				-- The leash: more than 2 tube radii off the centreline for 1.5 s snaps
				-- back to the last checkpoint — no drifting to the world's edge (#1902 R5).
				local off = S.offSpline(trackP, { x = at.X, y = at.Y, z = at.Z }, 48)
				if off > RaceTracks[1].radius * 2 then
					offFor += dt
					if offFor > 1.5 then
						local cp = cps[lastCp]
						base = CFrame.lookAt(cp, cps[lastCp % S.CHECKPOINTS + 1])
						pos, offFor = cp, 0
						at, face = cp, base :: CFrame
						d = (face :: CFrame).LookVector -- face down-tube from the checkpoint
					end
				else
					offFor = 0
				end
			end
			anchor.Anchored = true -- a respawn's new root would otherwise drop
			rig:PivotTo(CFrame.lookAt(at, at + d))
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
