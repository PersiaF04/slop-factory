--!strict
-- RaceFly (#1756 R2, #1862, #1902 R8-R10): the free-flight mover — while a race
-- runs, the UNANCHORED character (its physics client-owned, so the flight
-- replicates) flies at RaceTrack.SPEED x the RaceSpeed attribute, steered by held
-- binds, a stick or swipes: input rotates the heading itself, so the player owns
-- the race. A tiny idle nudge toward the next ring is the only assist; a stray
-- past 6 radii or 250 studs for 3 s re-seats ~70 studs before the required ring
-- (a countdown first, never a silent snap). The end puts them back on the pad;
-- the server owns every pass and bounds the reported path.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local RaceFly = {}

RaceFly.YAW, RaceFly.PITCH = 1.5, 1.0 -- rad/s turn rates on keys/stick
RaceFly.SWIPE_YAW, RaceFly.SWIPE_PITCH = 0.45, 0.3 -- rad a swipe turns
RaceFly.BANK, RaceFly.DEADZONE = 0.35, 0.15 -- roll into a turn; stick dead zone
-- The only assist (#1902 R10): an idle NUDGE rad/s turn toward the next ring, and
-- only after NUDGE_IDLE s of no input — any input wins at once.
RaceFly.NUDGE, RaceFly.NUDGE_IDLE = 0.3, 0.4
-- The GO/respawn seat (#1902 R11): GRACE s of no wrong-way/missed flags while the
-- nudge runs hot at NUDGE_HOT rad/s, so the racer lands pointed at the gate.
RaceFly.GRACE, RaceFly.NUDGE_HOT = 2, 0.6
RaceFly.LEAN = math.rad(-68) -- the prone glide pose: head toward the flight
-- The flyover (#1902 R10): INTRO_N shots INTRO_S s over the course, INTRO_LIFT up.
RaceFly.INTRO_N, RaceFly.INTRO_S, RaceFly.INTRO_LIFT = 6, 7, 26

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
	local pos: Vector3?, base: CFrame? = nil, nil -- the racer's spot and heading
	local held = { left = 0, right = 0, up = 0, down = 0 }
	local stickX, stickY = 0, 0 -- the gamepad's left stick, analog
	local far, lastInput, grace = 0, 0, 0 -- stray clock; input clock; post-respawn grace
	-- The chase cam's smoothed eye/look, a hard-snap flag, and the last frame's
	-- spot for the teleport check (#1902 R11).
	local camPos: Vector3?, camLook: Vector3?, snapCam, lastAt: Vector3? = nil, nil, false, nil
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
	-- The flyover (#1902 R10): a CutscenePath over the course the camera sweeps
	-- during the lobby and count. Stream the sweep's ground in before it's seen.
	local CutscenePath = require(ReplicatedStorage.Simulator.CutscenePath)
	local shots = S.flyover(trackP, RaceFly.INTRO_N, RaceFly.INTRO_LIFT)
	local intro = { id = "race-intro", keys = {}, hold = 0 }
	for i, shot in shots do
		intro.keys[i] = {
			t = (i - 1) * (RaceFly.INTRO_S / #shots),
			eye = { x = shot.eye.x, y = shot.eye.y, z = shot.eye.z },
			look = { x = shot.look.x, y = shot.look.y, z = shot.look.z },
			ease = "Sine",
		}
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(
					origin * Vector3.new(shot.eye.x, shot.eye.y, shot.eye.z)
				)
			end)
		end)
	end
	intro.keys[#intro.keys].t = RaceFly.INTRO_S
	local introT, introSeen, introSkip = 0, false, false
	local phase = "idle"
	-- Park at the mouth — set at arm and re-asserted on the first racing sync, so a
	-- late arm or mid-count respawn can't strand the run off the line (#1902 R5).
	local function park()
		-- Seat ~70 studs BEFORE the required ring's gate, facing its offset
		-- centre — a hands-off GO flies through it and the pass counts (#1902 R11).
		local s = S.seat(trackP, nextI)
		local at_ = Vector3.new(s.x, s.y, s.z)
		pos, base = at_, CFrame.lookAt(at_, cps[nextI])
		far, stickX, stickY, grace = 0, 0, 0, RaceFly.GRACE
		snapCam = true -- GO / a re-park re-seats the camera hard, no lerp (#1902 R11)
	end
	local function rootPart(): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart
	end
	local kiteM: Model? = nil -- the equipped kite slung under the rig (#1902 R11)
	-- With no KiteRig or glide animation, the read is a hang-glider: the player's
	-- tier kite welded massless under the root so it rides the prone pose.
	local function mountKite(root: BasePart, on: boolean)
		if kiteM then
			kiteM:Destroy()
			kiteM = nil
		end
		if not on then
			return
		end
		local store = ReplicatedStorage:FindFirstChild("KiteMeshes")
		local tiersM = ReplicatedStorage.Simulator:FindFirstChild("KiteTiers")
		if not (store and tiersM) then
			return -- a game without kite art flies the bare rig
		end
		-- A game's own shared module (games/<slug>/shared) — optional, and the
		-- checker can't path it: pcall-require like an asset probe (#1146).
		local ok, KiteTiers = pcall(require, tiersM)
		if not (ok and type(KiteTiers) == "table" and KiteTiers.TIERS) then
			return
		end
		local list = (KiteTiers :: any).TIERS
		local KiteLocker = require(ReplicatedStorage.Simulator.KiteLocker)
		local tier = list[KiteLocker.tierIndex(list, player:GetAttribute("Upgrade") or 0)]
		local src = tier and tier.mesh and store:FindFirstChild(tier.mesh)
		if not (src and src:IsA("Model")) then
			return
		end
		local m = src:Clone() :: Model
		pcall(function() -- cap the wing span ~8 studs whatever the art ships
			local _, size = m:GetBoundingBox()
			if math.max(size.X, size.Y, size.Z) > 8 then
				m:ScaleTo(8 / math.max(size.X, size.Y, size.Z))
			end
		end)
		m:PivotTo(root.CFrame * CFrame.new(0, -2.6, 0))
		for _, pt in m:GetDescendants() do
			if pt:IsA("BasePart") then
				pt.Anchored, pt.CanCollide, pt.Massless = false, false, true
				pt.CanQuery, pt.CanTouch = false, false
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = root, pt, pt
			end
		end
		-- Parented inside the rig, not workspace: rig:PivotTo carries the kite
		-- rigidly every frame; a workspace sibling would trail the weld a step
		-- behind and stutter.
		m.Parent, kiteM = root.Parent, m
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
			mountKite(root, true)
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
		local root0 = rootPart()
		if root0 then
			mountKite(root0, false)
		end
		player:SetAttribute("RaceMissed", nil)
		player:SetAttribute("RaceWrongWay", nil)
		player:SetAttribute("RaceReturn", nil)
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
			cam.FieldOfView = 70
		end
		camPos, camLook, lastAt = nil, nil, nil -- the next arm snaps fresh (#1902 R11)
	end
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		if
			state.phase == "lobby" -- the flyover rides the whole lobby + count (#1902 R10)
			or state.phase == "count"
			or state.phase == "racing"
		then
			arm()
			if state.phase == "lobby" and phase ~= "lobby" then
				introT, introSkip = 0, false -- a fresh race's sweep
			end
			phase = state.phase
			-- The first racing sync re-asserts the park: a late arm or a mid-count
			-- respawn can't strand the run starting off the line (#1902 round 5).
			if state.phase == "racing" and not live then
				park()
				introSeen = true -- the sweep's done by GO
			end
			live = state.phase == "racing" -- frozen at the line until the flag drops
			nextI = math.clamp(state.next or 1, 1, S.CHECKPOINTS)
		else
			phase = "idle"
			disarm()
		end
	end)
	UserInputService.TouchSwipe:Connect(function(direction)
		if not armed or not base then
			return
		end
		-- A swipe turns the heading once, like holding a key for a beat.
		local b = base :: CFrame
		if direction == Enum.SwipeDirection.Left then
			b *= CFrame.Angles(0, RaceFly.SWIPE_YAW, 0)
		elseif direction == Enum.SwipeDirection.Right then
			b *= CFrame.Angles(0, -RaceFly.SWIPE_YAW, 0)
		elseif direction == Enum.SwipeDirection.Up then
			b *= CFrame.Angles(RaceFly.SWIPE_PITCH, 0, 0)
		else
			b *= CFrame.Angles(-RaceFly.SWIPE_PITCH, 0, 0)
		end
		base, lastInput = b, os.clock()
		if _env.onRaceTutor then
			_env.onRaceTutor("steer")
		end
	end)
	-- The pad's left stick is analog (continuous, not an action): DPad binds cover the
	-- digital gamepad path; this only feeds the offset's velocity (DefencePlacement
	-- reads InputChanged the same way).
	-- After the first full sweep, a tap skips the intro (#1902 R10).
	local function skipTap()
		if introSeen and armed and phase ~= "racing" then
			introSkip = true
		end
	end
	UserInputService.TouchTap:Connect(function()
		skipTap()
	end)
	UserInputService.InputBegan:Connect(function(io: InputObject, sunk: boolean)
		local press = io.UserInputType == Enum.UserInputType.MouseButton1
			or io.KeyCode == Enum.KeyCode.ButtonA
		if not sunk and press then
			skipTap()
		end
	end)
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
		if armed and root and character and pos and base then
			local at, face, anchor, rig = pos, base, root, character
			local speed = S.SPEED * (player:GetAttribute("RaceSpeed") or 1)
			-- Input rotates the heading itself (#1902 R10): releasing the key stops the
			-- turn — R8's fixed-offset steering is what fought the player.
			local turn = held.left - held.right - stickX
			local tilt = held.up - held.down + stickY
			if turn ~= 0 or tilt ~= 0 then
				lastInput = os.clock()
				if _env.onRaceTutor then
					_env.onRaceTutor("steer")
				end
				face = face
					* CFrame.Angles(0, turn * RaceFly.YAW * dt, 0)
					* CFrame.Angles(tilt * RaceFly.PITCH * dt, 0, 0)
				base = face
			elseif live and (grace > 0 or os.clock() - lastInput > RaceFly.NUDGE_IDLE) then
				-- The only assist: an idle nudge toward the NEXT ring — input still
				-- wins (it's the other branch). It runs hot through the grace window.
				local ring = cps[nextI]
				local d0 = face.LookVector
				local d1 = S.steer(
					{ x = d0.X, y = d0.Y, z = d0.Z },
					{ x = ring.X - at.X, y = ring.Y - at.Y, z = ring.Z - at.Z },
					(if grace > 0 then RaceFly.NUDGE_HOT else RaceFly.NUDGE) * dt
				)
				face = CFrame.lookAt(Vector3.zero, Vector3.new(d1.x, d1.y, d1.z))
				base = face
			end
			local d = face.LookVector
			if live then -- frozen at the line until the flag drops
				grace = math.max(0, grace - dt)
				at += d * speed * dt
				pos = at
				-- The return rule: past 6 radii or 250 studs from the next ring for
				-- 3 s, respawn at the last ring — a countdown first, never silent.
				local ring = cps[nextI]
				local far2 = S.stray(
					trackP,
					{ x = at.X, y = at.Y, z = at.Z },
					{ x = ring.X, y = ring.Y, z = ring.Z }
				)
				local snap
				snap, far = S.returnIn(far2, far, dt)
				if snap then
					-- Seat before the required gate, never on it — the old
					-- at-the-ring respawn was the ~6 s wrong-way loop (#1902 R11).
					local rp = S.seat(trackP, nextI)
					local cp = Vector3.new(rp.x, rp.y, rp.z)
					pos, far = cp, 0
					at = cp
					base = CFrame.lookAt(cp, ring) -- face the gate to pass
					face = base :: CFrame
					d = face.LookVector
					grace = RaceFly.GRACE
					snapCam = true -- a respawn re-seats the camera hard (#1902 R11)
				end
				-- Attributes the race HUD reads (names agreed with the R-HUD lane):
				-- grace keeps wrong-way/missed quiet right after a seat (#1902 R11).
				local pp = { x = at.X, y = at.Y, z = at.Z }
				player:SetAttribute(
					"RaceMissed",
					if grace <= 0 then (S.missed(trackP, nextI, pp) or nil) else nil
				)
				player:SetAttribute("RaceReturn", if far2 then math.max(0, 3 - far) else nil)
				player:SetAttribute(
					"RaceWrongWay",
					if grace <= 0
						then (S.wrongWay(
							{ x = d.X, y = d.Y, z = d.Z },
							{ x = ring.X - at.X, y = ring.Y - at.Y, z = ring.Z - at.Z }
						) or nil)
						else nil
				)
			end
			-- A slight bank into the turn over a prone lean — the rig reads as a
			-- gliding kite, not an upright avatar floating (#1902 R11). The heading
			-- itself never rolls or pitches: both are pose only.
			rig:PivotTo(
				CFrame.lookAt(at, at + d)
					* CFrame.Angles(0, 0, turn * RaceFly.BANK)
					* CFrame.Angles(RaceFly.LEAN, 0, 0)
			)
			anchor.AssemblyAngularVelocity = Vector3.zero
			anchor.AssemblyLinearVelocity = if live then d * speed else Vector3.zero
			-- The camera: the flyover while the lobby and count run (skippable once
			-- seen), then a smooth chase framing the next ring (#1902 R7+R10).
			local cam = workspace.CurrentCamera
			if cam then
				if cam.CameraType ~= Enum.CameraType.Scriptable then
					cam.CameraType = Enum.CameraType.Scriptable
				end
				introT += dt
				local sweep = not introSkip
					and phase ~= "racing"
					and introT < CutscenePath.duration(intro)
				if sweep then
					local pose = CutscenePath.sample(intro, introT)
					local eye = origin * Vector3.new(pose.eye.x, pose.eye.y, pose.eye.z)
					local look = origin * Vector3.new(pose.look.x, pose.look.y, pose.look.z)
					cam.CFrame = CFrame.lookAt(eye, look)
					introSeen = introSeen or pose.done
				else
					-- The chase (#1902 R11): behind the flight and looking ALONG it —
					-- the old aim-at-the-ring swung sideways the moment the heading
					-- left the ring line ("camera angle is fucked"). chaseLook only
					-- biases toward the ring inside its cone; position and rotation
					-- lerp apart so turns stay smooth but never lose the kite.
					local eye = at - d * 12 + Vector3.new(0, 4, 0)
					local lk = S.chaseLook(
						{ x = at.X, y = at.Y, z = at.Z },
						{ x = d.X, y = d.Y, z = d.Z },
						{ x = cps[nextI].X, y = cps[nextI].Y, z = cps[nextI].Z }
					)
					local look = Vector3.new(lk.x, lk.y + 3, lk.z) -- the kite sits a touch low
					local jumped = lastAt ~= nil and (at - (lastAt :: Vector3)).Magnitude > 100
					if snapCam or jumped or camPos == nil or camLook == nil then
						camPos, camLook, snapCam = eye, look, false
					else
						local cp, cl = camPos :: Vector3, camLook :: Vector3
						camPos = cp + (eye - cp) * math.min(1, dt * 10)
						camLook = cl + (look - cl) * math.min(1, dt * 6)
					end
					cam.CFrame = CFrame.lookAt(camPos :: Vector3, camLook :: Vector3)
					cam.FieldOfView = 70
						+ math.max(0, (player:GetAttribute("RaceSpeed") or 1) - 1) * 24
					lastAt = at
				end
			end
		end
	end)
end

return RaceFly
