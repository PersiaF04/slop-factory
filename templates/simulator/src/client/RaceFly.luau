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
	local armed, live = false, false
	-- While armed the tube ride crosses altitude bands — ZoneTransition's position read
	-- yields nil so no zone card plays mid-run (#1902 round 4).
	_env.raceFlying = function()
		return armed
	end
	local yaw, pitch = 0, 0
	local pos: Vector3?, base: CFrame? = nil, nil
	local held = { left = 0, right = 0, up = 0, down = 0 }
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
	local function arm()
		local root = rootPart()
		if not armed and root then
			root.Anchored = true -- lock before the calls below; the kite carries you
			armed, yaw, pitch = true, 0, 0
			local v1, v2 = track[1], track[2] -- the tube's mouth, aimed at the next ring
			pos, base = v1, CFrame.lookAt(v1, v2)
			steer(true)
		end
	end
	local function disarm()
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
	end
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		if state.phase == "count" or state.phase == "racing" then
			arm()
			live = state.phase == "racing" -- frozen at the line until the flag drops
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
			end
			anchor.Anchored = true -- a respawn's new root would otherwise drop
			rig:PivotTo(CFrame.lookAt(at, at + d))
		end
	end)
end

return RaceFly
