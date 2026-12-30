--!strict
-- RaceFly (#1756 R2, #1862, #1902 R8-R12): the free-flight mover — while a race
-- runs, the UNANCHORED character (its physics client-owned, so the flight
-- replicates) flies at RaceTrack.SPEED x the RaceSpeed attribute, steered by the
-- mouse's offset from screen centre, keys, a stick or the phone's left virtual
-- stick: input rotates the heading itself, so the player owns the race. The
-- pilot hangs under the equipped kite on a control bar — the kite banks into
-- turns and leads a beat ahead, the rig trails it on a lag spring. A tiny idle
-- nudge toward the next ring is the only assist; a stray past 6 radii or 250
-- studs for 3 s re-seats ~70 studs before the required ring (a countdown first,
-- never a silent snap). The end puts them back on the pad; the server owns
-- every pass and bounds the reported path.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local RaceFly = {}

RaceFly.YAW, RaceFly.PITCH = 2.0, 1.4 -- rad/s turn caps on keys/stick/mouse (#1902 R12 pace)
RaceFly.MOUSE_K = 0.006 -- mouse delta px -> virtual stick units (lock-centre steering)
RaceFly.SPRING = 4 -- /s the mouse's virtual stick springs back to zero
RaceFly.BANK, RaceFly.DEADZONE = 0.35, 0.15 -- roll into a turn; stick dead zone
RaceFly.DAMP = 12 -- the turn rate chases its target: eased in and out, never instant
RaceFly.LEVEL = 1.5 -- /s the pitch pulls back to level while nobody's tilting
-- The assist is a safety net, never an autopilot (#1902 R15): during GRACE it
-- steers hot at NUDGE_HOT; after that it only engages while the heading is more
-- than NUDGE_DEG off the next gate, then holds until near-aligned — hysteresis,
-- so the weak NUDGE rate still converges instead of orbiting the gate. Any
-- input wins at once (NUDGE_IDLE s of stillness arms it).
RaceFly.NUDGE, RaceFly.NUDGE_IDLE = 0.35, 0.4
RaceFly.NUDGE_DEG, RaceFly.NUDGE_OFF = math.rad(45), math.rad(6)
-- The GO/respawn seat (#1902 R11): GRACE s of no wrong-way/missed flags while the
-- nudge runs hot at NUDGE_HOT rad/s, so the racer lands pointed at the gate.
RaceFly.GRACE, RaceFly.NUDGE_HOT = 2, 1.5
-- The hang rig (#1902 R12): the kite floats HANG_UP studs up and HANG_FWD ahead,
-- the pilot hangs under it on a control bar, body trailing TRAIL rad; SWAY is how
-- far the pilot lags out of a full-rate turn. Wing span caps at KITE_SPAN.
RaceFly.TRAIL = math.rad(-14)
RaceFly.HANG_UP, RaceFly.HANG_FWD = 5.5, 2
RaceFly.SWAY, RaceFly.KITE_SPAN = 1.6, 12
-- The flyover (#1902 R10): INTRO_N shots INTRO_S s over the course, INTRO_LIFT up.
RaceFly.INTRO_N, RaceFly.INTRO_S, RaceFly.INTRO_LIFT = 6, 7, 26

function RaceFly.mount(_env: any, remotes: any, pad: BasePart)
	local S = require(ReplicatedStorage.Simulator.RaceTrack)
	local RaceTracks = require(ReplicatedStorage.Simulator.RaceTracks)
	local Actions = require(ReplicatedStorage.Framework.device.Actions)
	local Device = require(ReplicatedStorage.Framework.device.Device)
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
	local stickX, stickY = 0, 0 -- the left stick, analog (pad and phone share it)
	local vstickX, vstickY = 0, 0 -- the mouse's delta-driven virtual stick (R13)
	local mouseLocked = false -- MouseBehavior.LockCenter while racing on KB+M
	local jumpStore: any = nil -- the humanoid's jump values, hidden while racing
	-- Damped turn rates, the pilot's lateral lag and the kite's lagged roll.
	local yawV, pitchV, sway, roll = 0, 0, 0, 0
	-- Stray clock, wrong-way clock (held 2 s, #1902 R12), input clock, grace.
	local far, wrongT, lastInput, grace = 0, 0, 0, 0
	local nudgeOn = false -- the safety-net latch: engages >45 deg off, releases aligned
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
	local introKeys, introDwells = {}, {}
	for i, shot in shots do
		introKeys[i] = {
			eye = { x = shot.eye.x, y = shot.eye.y, z = shot.eye.z },
			look = { x = shot.look.x, y = shot.look.y, z = shot.look.z },
		}
		introDwells[i] = 0 -- a continuous sweep: no holds, one spline fills INTRO_S
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(
					origin * Vector3.new(shot.eye.x, shot.eye.y, shot.eye.z)
				)
			end)
		end)
	end
	local intro = CutscenePath.path("race-intro", introKeys, introDwells, RaceFly.INTRO_S)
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
		far, wrongT, stickX, stickY, vstickX, vstickY, grace = 0, 0, 0, 0, 0, 0, RaceFly.GRACE
		yawV, pitchV, sway, roll = 0, 0, 0, 0 -- no held turn survives a seat
		nudgeOn = false
		snapCam = true -- GO / a re-park re-seats the camera hard, no lerp (#1902 R11)
	end
	local function rootPart(): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart
	end
	local rigParts: any = nil -- kite + bar + string beams over the pilot (#1902 R12)
	-- The hang rig: the equipped tier kite ANCHORED above (the frame loop pivots
	-- it so it can bank and lead), a control bar welded to the root, two string
	-- Beams from the bar ends to the wing, wingtip Trails unless Lite/reduced.
	local function mountRig(root: BasePart, on: boolean)
		if rigParts then
			rigParts.kite:Destroy()
			rigParts.bar:Destroy()
			rigParts = nil
		end
		if not on then
			return
		end
		local store = ReplicatedStorage:FindFirstChild("KiteMeshes")
		local tiersM = ReplicatedStorage.Simulator:FindFirstChild("KiteTiers")
		local m: Model? = nil
		if store and tiersM then
			-- A game's own shared module — optional, and the checker can't path
			-- it: pcall-require like an asset probe (#1146).
			local ok, KiteTiers = pcall(require, tiersM)
			if ok and type(KiteTiers) == "table" and (KiteTiers :: any).TIERS then
				local list = (KiteTiers :: any).TIERS
				local KiteLocker = require(ReplicatedStorage.Simulator.KiteLocker)
				local tier = list[KiteLocker.tierIndex(list, player:GetAttribute("Upgrade") or 0)]
				local src = tier and tier.mesh and store:FindFirstChild(tier.mesh)
				if src and src:IsA("Model") then
					m = src:Clone() :: Model
				end
			end
		end
		if not m then
			-- A game without kite art still reads as a glider: a flat wing part.
			local w = Instance.new("Model")
			local wing = Instance.new("Part")
			wing.Size = Vector3.new(10, 0.15, 2.4)
			wing.Color = Color3.fromRGB(255, 212, 59)
			wing.Parent = w
			w.PrimaryPart = wing
			m = w
		end
		local km = m :: Model
		pcall(function() -- cap the wing span at KITE_SPAN whatever the art ships
			local _, size = km:GetBoundingBox()
			local big = math.max(size.X, size.Y, size.Z)
			if big > RaceFly.KITE_SPAN then
				km:ScaleTo(RaceFly.KITE_SPAN / big)
			end
		end)
		for _, pt in km:GetDescendants() do
			if pt:IsA("BasePart") then
				-- Anchored on purpose: PivotTo drives the kite a beat ahead of the
				-- pilot — it mustn't ride the rig's weld and lag a physics step.
				pt.Anchored, pt.CanCollide = true, false
				pt.CanQuery, pt.CanTouch = false, false
				-- See-through for the LOCAL pilot only: the kite fills the frame
				-- centre otherwise; peers and bots rig through RaceRigs, opaque.
				pt.LocalTransparencyModifier = 0.65
			end
		end
		km.Parent = workspace
		-- The control bar: a thin part welded at hand height, riding the rig.
		local bar = Instance.new("Part")
		bar.Name, bar.Size = "RaceBar", Vector3.new(1.9, 0.16, 0.16)
		bar.Anchored, bar.CanCollide, bar.Massless = false, false, true
		bar.CanQuery, bar.CanTouch = false, false
		bar.Color = Color3.fromRGB(70, 60, 55)
		bar.CFrame = root.CFrame * CFrame.new(0, 1.9, -0.55)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = root, bar, bar
		bar.Parent = root.Parent -- inside the rig: PivotTo carries it rigidly
		local prim = km.PrimaryPart or km:FindFirstChildWhichIsA("BasePart", true)
		local beams, streaks = {}, {}
		if prim then
			local span = 4
			pcall(function()
				span = math.max((km:GetBoundingBox() :: any).X, 4)
			end)
			for side = -1, 1, 2 do
				local a0 = Instance.new("Attachment")
				a0.Position = Vector3.new(side * span * 0.42, -0.1, 0)
				a0.Parent = prim
				local a1 = Instance.new("Attachment")
				a1.Position = Vector3.new(side * 0.85, 0, 0)
				a1.Parent = bar
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = a0, a1
				b.Width0, b.Width1 = 0.07, 0.07
				b.Segments = 8
				b.FaceCamera = true
				b.Transparency = NumberSequence.new(0.65) -- see-through like the kite
				b.Parent = bar
				beams[#beams + 1] = b
				-- Wind streaks off the wingtips (Lite/reduced-motion drops them).
				if _env.motion and _env.motion.enabled() then
					local a2 = Instance.new("Attachment")
					a2.Position = Vector3.new(side * span * 0.48, 0.3, 0)
					a2.Parent = prim
					local a3 = Instance.new("Attachment")
					a3.Position = Vector3.new(side * span * 0.48, -0.3, 0)
					a3.Parent = prim
					local tr = Instance.new("Trail")
					tr.Attachment0, tr.Attachment1 = a2, a3
					tr.Lifetime, tr.MinLength = 0.35, 0.4
					tr.LightEmission = 0.6
					tr.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
					tr.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.55),
						NumberSequenceKeypoint.new(1, 1),
					})
					tr.Parent = prim
					table.insert(streaks, tr)
				end
			end
		end
		rigParts = { kite = km, bar = bar, beams = beams, streaks = streaks }
	end
	-- The always-on guide: a soft wedge arrow ahead of the kite pointing at the
	-- next ring, so the target is in the flight line, not just on the HUD.
	local guideP: BasePart? = nil
	local function guide(on: boolean)
		if on and not guideP then
			local w = Instance.new("WedgePart")
			w.Name, w.Anchored, w.CanCollide = "RaceGuide", true, false
			w.CanQuery, w.CanTouch = false, false
			w.Material, w.Transparency = Enum.Material.Neon, 0.35
			w.Color = Color3.fromRGB(255, 212, 59)
			w.Size = Vector3.new(2.4, 1, 3.4)
			w.Parent = workspace
			guideP = w
		elseif not on and guideP then
			guideP:Destroy()
			guideP = nil
		end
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
					menu = true, -- a touch device steers on the left virtual stick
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
			-- Hide the touch jump button the supported way (#1902 R17): zeroing the
			-- humanoid's jump on the client rig makes Roblox drop the JumpButton, so
			-- BOOST takes its scale-anchored arc spot instead of floating beside an
			-- empty gap. Stored values restore on every disarm path.
			jumpStore = {
				hum = humanoid,
				power = humanoid.JumpPower,
				height = humanoid.JumpHeight,
				use = humanoid.UseJumpPower,
			}
			humanoid.JumpPower, humanoid.JumpHeight = 0, 0
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			mountRig(root, true)
			guide(true)
			armed = true
			park()
			steer(true)
			if UserInputService.MouseEnabled and Device.read().preferred == "keyboard" then
				-- Flight-style steering (#1902 R13): the cursor locks to centre and
				-- the mouse feeds a virtual stick by DELTA — a parked, unfocused or
				-- corner-sitting cursor can no longer hold a turn forever.
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
				mouseLocked = true
			end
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
		if mouseLocked then -- hand the cursor back on every exit path (#1902 R13)
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			mouseLocked = false
		end
		vstickX, vstickY = 0, 0
		local root0 = rootPart()
		if root0 then
			mountRig(root0, false)
		end
		guide(false)
		player:SetAttribute("RaceMissed", nil)
		player:SetAttribute("RaceWrongWay", nil)
		player:SetAttribute("RaceReturn", nil)
		local root, character = rootPart(), player.Character
		if root and character then
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.PlatformStand = false
				if jumpStore and humanoid == jumpStore.hum then -- the touch jump
					-- comes back on every exit path (#1902 R17); a respawned
					-- humanoid carries defaults already, so only the same one restores
					humanoid.JumpPower, humanoid.JumpHeight = jumpStore.power, jumpStore.height
					humanoid.UseJumpPower = jumpStore.use
				end
			end
			jumpStore = nil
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
	-- The left stick is analog (continuous, not an action): DPad binds cover the
	-- digital gamepad path and the touch thumbstick arrives on the same channel
	-- (DefencePlacement reads InputChanged the same way). No swipe steering —
	-- the phone's left virtual stick IS this stick (#1902 R12).
	UserInputService.InputChanged:Connect(function(io: InputObject)
		if io.KeyCode == Enum.KeyCode.Thumbstick1 then -- device-check: ignore (the gamepad/touch stick)
			stickX = if math.abs(io.Position.X) > RaceFly.DEADZONE then io.Position.X else 0
			stickY = if math.abs(io.Position.Y) > RaceFly.DEADZONE then io.Position.Y else 0
		end
		if mouseLocked and io.UserInputType == Enum.UserInputType.MouseMovement then -- device-check: ignore (lock-centre delta steering)
			vstickX = math.clamp(vstickX + io.Delta.X * RaceFly.MOUSE_K, -1, 1)
			vstickY = math.clamp(vstickY + io.Delta.Y * RaceFly.MOUSE_K, -1, 1)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		-- A dropped window can hold held/stick values forever (their ending
		-- events never arrive); zero every channel so the kite flies straight.
		vstickX, vstickY, stickX, stickY = 0, 0, 0, 0
		held.left, held.right, held.up, held.down = 0, 0, 0, 0
	end)
	RunService.RenderStepped:Connect(function(dt)
		if wantArm then
			arm() -- the rig or camera may have streamed in since the count sync (#1902 R5)
		end
		if not armed then
			return -- between races the root lookup is the loop's only cost
		end
		local root, character = rootPart(), player.Character
		if root and character and pos and base then
			local at, face, anchor, rig = pos, base, root, character
			local speed = S.speedOf(trackP) * (player:GetAttribute("RaceSpeed") or 1)
			local cam = workspace.CurrentCamera
			-- Screen-relative steering (#1902 R12/R13): keys, the stick and the
			-- mouse's springy virtual stick all feed ONE -1..1 offset per axis
			-- through S.mouseTurn's deadzone->cap curve; the rate eases in and
			-- out. The stick decays first so no input means no sustained turn.
			vstickX, vstickY = S.stickDecay(vstickX, vstickY, RaceFly.SPRING, dt)
			local invY = if _env.invertY and _env.invertY() then -1 else 1
			local ox = math.clamp(held.left - held.right - stickX - vstickX, -1, 1)
			local oy = math.clamp((held.up - held.down + stickY - vstickY) * invY, -1, 1)
			local yawT = S.mouseTurn(ox, RaceFly.YAW)
			local pitchT = S.mouseTurn(oy, RaceFly.PITCH)
			local dampK = 1 - math.exp(-RaceFly.DAMP * dt)
			yawV += (yawT - yawV) * dampK
			pitchV += (pitchT - pitchV) * dampK
			if math.abs(ox) > S.TURN_DZ or math.abs(oy) > S.TURN_DZ then
				lastInput = os.clock()
				if _env.onRaceTutor then
					_env.onRaceTutor("steer")
				end
			end
			if math.abs(yawV) > 1e-3 or math.abs(pitchV) > 1e-3 then
				face = face :: CFrame
					* CFrame.Angles(0, yawV * dt, 0)
					* CFrame.Angles(pitchV * dt, 0, 0)
				base = face
			elseif live and (grace > 0 or os.clock() - lastInput > RaceFly.NUDGE_IDLE) then
				-- The only assist — a safety net, not an autopilot (#1902 R15): hot
				-- during grace; after that it steers only while the heading is more
				-- than NUDGE_DEG off the next gate, easing off near-aligned. Input
				-- still wins (it's the other branch).
				local ring = cps[nextI]
				local d0 = (face :: CFrame).LookVector
				local gx, gy, gz = ring.X - at.X, ring.Y - at.Y, ring.Z - at.Z
				local gl = math.sqrt(gx * gx + gy * gy + gz * gz)
				local cosA = if gl > 1e-6
					then math.clamp((d0.X * gx + d0.Y * gy + d0.Z * gz) / gl, -1, 1)
					else 1
				local off = math.acos(cosA)
				local rate
				if grace > 0 then
					rate, nudgeOn = RaceFly.NUDGE_HOT, true
				else
					if off > RaceFly.NUDGE_DEG then
						nudgeOn = true
					elseif off < RaceFly.NUDGE_OFF then
						nudgeOn = false
					end
					rate = if nudgeOn then RaceFly.NUDGE else 0
				end
				if rate > 0 then
					local d1 = S.steer(
						{ x = d0.X, y = d0.Y, z = d0.Z },
						{ x = gx, y = gy, z = gz },
						rate * dt
					)
					face = CFrame.lookAt(Vector3.zero, Vector3.new(d1.x, d1.y, d1.z))
					base = face
				end
			end
			-- Pitch auto-levels while nobody's tilting (#1902 R12); the same
			-- rebuild also clears any residual roll out of the heading.
			if math.abs(oy) <= S.TURN_DZ then
				local lv = (face :: CFrame).LookVector
				local nl = Vector3.new(lv.X, lv.Y * (1 - math.min(1, RaceFly.LEVEL * dt)), lv.Z)
				if nl.Magnitude > 1e-4 then
					face = CFrame.lookAt(Vector3.zero, nl.Unit)
					base = face
				end
			end
			local d = (face :: CFrame).LookVector
			if live then -- frozen at the line until the flag drops
				grace = math.max(0, grace - dt)
				at += d * speed * dt
				pos = at
				-- Local pass prediction (#1902 R14): crossing the drawn ring's disc
				-- advances nextI at once, so the seat/nudge chase the real next gate
				-- even between syncs — the server's next re-clamps it every push.
				local ring = cps[nextI]
				local rd2 = (at.X - ring.X) ^ 2 + (at.Y - ring.Y) ^ 2 + (at.Z - ring.Z) ^ 2
				if rd2 <= (trackP.radius * S.RING_SCALE) ^ 2 then
					nextI = nextI % S.CHECKPOINTS + 1
					ring = cps[nextI]
				end
				-- The return rule: past 6 radii or 250 studs from the next ring for
				-- 3 s, respawn at the last ring — a countdown first, never silent.
				local far2 = S.stray(
					trackP,
					{ x = at.X, y = at.Y, z = at.Z },
					{ x = ring.X, y = ring.Y, z = ring.Z }
				)
				local snap
				snap, far = S.returnIn(far2, far, dt)
				-- While the tutorial teaches, no return can fire (#1902 R13): the
				-- banner only hushed the flags before and a stray clock still
				-- respawned the racer mid-lesson.
				local tutoring = player:GetAttribute("RaceTutorial") == true
				if tutoring then
					snap, far = false, 0
				end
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
					yawV, pitchV, sway, roll = 0, 0, 0, 0 -- no held turn survives it
					snapCam = true -- a respawn re-seats the camera hard (#1902 R11)
				end
				-- Attributes the race HUD reads (names agreed with the R-HUD lane):
				-- grace keeps wrong-way/missed quiet right after a seat (#1902 R11).
				local pp = { x = at.X, y = at.Y, z = at.Z }
				player:SetAttribute(
					"RaceMissed",
					if grace <= 0 and not tutoring
						then (S.missed(trackP, nextI, pp) or nil)
						else nil
				)
				player:SetAttribute(
					"RaceReturn",
					if far2 and not tutoring then math.max(0, 3 - far) else nil
				)
				-- Wrong-way is forgiving (#1902 R12): >110 deg off the ring AND held
				-- for 2 s — a glance aside or a wide banked turn never flags.
				local whit
				whit, wrongT = S.returnIn(
					S.wrongWay(
						{ x = d.X, y = d.Y, z = d.Z },
						{ x = ring.X - at.X, y = ring.Y - at.Y, z = ring.Z - at.Z }
					),
					wrongT,
					dt,
					2
				)
				player:SetAttribute(
					"RaceWrongWay",
					if grace <= 0 and whit and not tutoring then true else nil
				)
			else
				wrongT = 0
			end
			-- The hang pose (#1902 R12): the pilot hangs upright under the kite,
			-- body trailing a touch, lagging out of turns on the sway spring; the
			-- kite leads above and ahead, banking more than the pilot. Heading
			-- itself never rolls or pitches: both are pose only.
			sway += (yawV / RaceFly.YAW * RaceFly.SWAY - sway) * math.min(1, dt * 6)
			local side = (face :: CFrame).RightVector * sway
			rig:PivotTo(
				CFrame.lookAt(at - side, at - side + d)
					* CFrame.Angles(RaceFly.TRAIL, 0, yawV / RaceFly.YAW * RaceFly.BANK)
			)
			if rigParts then
				local kitAt = at + d * RaceFly.HANG_FWD + Vector3.new(0, RaceFly.HANG_UP, 0)
				roll += (yawV / RaceFly.YAW * 0.55 - roll) * math.min(1, dt * 8)
				rigParts.kite:PivotTo(
					CFrame.lookAt(kitAt, kitAt + d) * CFrame.Angles(RaceFly.TRAIL * 0.3, 0, -roll)
				)
				local flut = os.clock() * 7 -- the strings flutter a little at speed
				for i, b in rigParts.beams do
					b.CurveSize0 = math.sin(flut + i) * 1.1
				end
				-- Lite can land mid-race (#1569): the wingtip streaks follow the gate each
				-- frame; the bridle Beams are the glider's rigging and always draw.
				local juice = _env.motion ~= nil and _env.motion.enabled()
				for _, tr in rigParts.streaks do
					tr.Enabled = juice
				end
			end
			if guideP then -- the soft arrow ahead of the kite, aimed at the ring
				local ring = cps[nextI]
				guideP.CFrame =
					CFrame.lookAt(at + d * 11 + Vector3.new(0, RaceFly.HANG_UP + 1.5, 0), ring)
			end
			anchor.AssemblyAngularVelocity = Vector3.zero
			anchor.AssemblyLinearVelocity = if live then d * speed else Vector3.zero
			-- The camera: the flyover while the lobby and count run (skippable once
			-- seen), then a smooth chase framing pilot and kite (#1902 R10+R12).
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
					-- The chase (#1902 R11+R12/R15): low behind the kite, which hangs
					-- see-through in the upper third — the course reads open under it.
					-- Position and rotation lerp apart so turns stay smooth but never
					-- lose the glider. FOV still widens with speed.
					local speedFrac = math.clamp(speed / (S.SPEED * S.BOOST.speed), 0, 1)
					local eye = at - d * 14 + Vector3.new(0, 4, 0)
					local look = at + d * 50 + Vector3.new(0, 6, 0)
					local jumped = lastAt ~= nil and (at - (lastAt :: Vector3)).Magnitude > 100
					if snapCam or jumped or camPos == nil or camLook == nil then
						camPos, camLook, snapCam = eye, look, false
					else
						local cp, cl = camPos :: Vector3, camLook :: Vector3
						camPos = cp + (eye - cp) * math.min(1, dt * 10)
						camLook = cl + (look - cl) * math.min(1, dt * 6)
					end
					cam.CFrame = CFrame.lookAt(camPos :: Vector3, camLook :: Vector3)
					cam.FieldOfView = 70 + 15 * speedFrac
					lastAt = at
				end
			end
		end
	end)
end

return RaceFly
