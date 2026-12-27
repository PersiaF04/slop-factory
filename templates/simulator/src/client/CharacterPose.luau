--!strict
-- CharacterPose (#1217, part of #1175): the flyers' character states on their R15 joints. The
-- states are hold (a kite out), pull (your tap's tug), glide (riding the kite down), flare (the
-- landing after a glide or a dive) and celebrate (your level up), picked by shared/CharacterPose.
-- Ten times a second your character and the nearest flyers (up to a device cap) are read: a
-- downward ray for the ground, the root's fall speed, and the KiteGrip. Every frame, after the
-- Animator has posed the joints, the blended offsets are layered onto each Motor6D.Transform.
-- So the walk and idle play on underneath, and the pose is drawn locally and never sent.
--
-- The animation assets come from the owner's Studio session. Once Simulator.PoseGraph (an
-- Animation for the Animation Graph) exists, your character plays it, the picked state goes to
-- its "State" parameter (AnimationTrack:SetParameter), and the procedural offsets stand down.
-- Gated motion (reduced motion, Effects: Lite) snaps the poses instead of blending them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Simulator = game:GetService("ReplicatedStorage"):WaitForChild("Simulator")
local CharacterPose = require(Simulator.CharacterPose)
local KiteWorld = require(script.Parent.KiteWorld)

local Pose = {}

local PERIOD, REACH, DIVE = 0.1, 90, 60 -- s between reads, studs posed, a dive's fall in studs/s
local CAP = table.freeze({ lowEnd = 1, phone = 4, default = 8 }) -- characters posed, yours first

type Flyer = {
	character: Model,
	root: BasePart,
	joints: { [string]: Motor6D },
	weights: { [string]: number },
	state: string?,
	slowFall: number,
	grounded: boolean,
	gliding: boolean,
	fall: number, -- the last airborne fall speed
	flareAt: number,
	base: { [Motor6D]: CFrame }, -- the Animator's pose under our last write
	wrote: { [Motor6D]: CFrame },
	track: any?, -- the Animation Graph's track, once the owner supplies it
}

function Pose.mount(motion: any, Device: any)
	local me = Players.LocalPlayer
	local flyers: { [Player]: Flyer } = {}
	local posed: { Flyer } = {}
	local cheerAt, level = -math.huge, me:GetAttribute("Upgrade") :: number?
	me:GetAttributeChangedSignal("Upgrade"):Connect(function()
		local now = (me:GetAttribute("Upgrade") :: number?) or 0
		if level and now > level then -- a buy, not the save load's first value
			cheerAt = os.clock()
		end
		level = now
	end)
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude

	local function release(f: Flyer)
		for joint, mark in f.wrote do
			if joint.Transform == mark then
				joint.Transform = f.base[joint] -- hand the joint back to the Animator
			end
		end
		table.clear(f.wrote)
	end

	local function bind(player: Player, character: Model)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not (root and root:IsA("BasePart") and character.Parent) then
			return
		end
		local joints = {}
		for _, name in CharacterPose.JOINTS do
			local joint = character:FindFirstChild(name, true)
			if joint and joint:IsA("Motor6D") then
				joints[name] = joint
			end
		end
		local f: Flyer = {
			character = character,
			root = root,
			joints = joints,
			weights = {},
			slowFall = 0,
			grounded = true,
			gliding = false,
			fall = 0,
			flareAt = -math.huge,
			base = {},
			wrote = {},
		}
		local graph = Simulator:FindFirstChild("PoseGraph")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if player == me and graph and graph:IsA("Animation") and animator then
			local ok, track = pcall(animator.LoadAnimation, animator, graph)
			if ok and track then
				track:Play()
				f.track = track
			end
		end
		flyers[player] = f
	end

	local function read(player: Player, f: Flyer, now: number)
		local root = f.root
		ray.FilterDescendantsInstances = { f.character }
		local hang = root.Size.Y / 2 + 3.2 -- an R15 root's hip height, and a little give
		local grounded = workspace:Raycast(root.Position, Vector3.new(0, -hang, 0), ray) ~= nil
		local vy = root.AssemblyLinearVelocity.Y
		local k = CharacterPose.TUNING
		if grounded then
			if not f.grounded and (f.gliding or f.fall > DIVE) then
				f.flareAt = now
			end
			f.slowFall, f.gliding, f.fall = 0, false, 0
		else
			f.slowFall = if vy >= -k.glideSink and vy <= 20 then f.slowFall + PERIOD else 0
			f.gliding, f.fall = f.slowFall >= k.glideAfter, math.max(-vy, 0)
		end
		f.grounded = grounded
		local state = CharacterPose.pick({
			kite = f.character:FindFirstChild("KiteGrip", true) ~= nil,
			grounded = grounded,
			slowFall = f.slowFall,
			sinceFlare = now - f.flareAt,
			sinceCheer = if player == me then now - cheerAt else math.huge,
			tug = if player == me then KiteWorld.held() else 0,
		})
		if state ~= f.state and f.track then
			pcall(f.track.SetParameter, f.track, "State", state or "none")
		end
		f.state = state
	end

	local cap, since, recap = CAP.default, 0, math.huge
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		recap += dt
		if since < PERIOD then
			return
		end
		since = 0
		if recap >= 2 then
			local d = Device.read(workspace:GetRealPhysicsFPS())
			recap, cap =
				0, if d.lowEnd then CAP.lowEnd elseif d.smallScreen then CAP.phone else CAP.default
		end
		local camera, now = workspace.CurrentCamera, os.clock()
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local near = {}
		for player, f in flyers do
			if not f.character.Parent then
				flyers[player] = nil
			elseif player == me then
				table.insert(near, { f = f, d = -1, p = player })
			elseif (f.root.Position - eye).Magnitude < REACH then
				table.insert(near, { f = f, d = (f.root.Position - eye).Magnitude, p = player })
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		local keep = {}
		for i = 1, math.min(cap, #near) do
			keep[near[i].f] = true
			read(near[i].p, near[i].f, now)
		end
		for _, f in posed do
			if not keep[f] then
				release(f)
			end
		end
		posed = {}
		for f in keep do
			table.insert(posed, f)
		end
	end)

	-- After the Animator (PreAnimation, then animation) and before physics: layer the offsets.
	RunService.PreSimulation:Connect(function(dt: number)
		local gated = not motion.enabled()
		for _, f in posed do
			f.weights = CharacterPose.blend(f.weights, f.state, dt, gated)
			if f.track then
				continue
			end
			for name, joint in f.joints do
				-- A joint no animation moves still holds our last write: layer on its base again.
				local now = joint.Transform
				local base = if f.wrote[joint] == now then f.base[joint] else now
				local x, y, z = CharacterPose.offset(f.weights, name)
				joint.Transform = base * CFrame.Angles(x, y, z)
				f.base[joint], f.wrote[joint] = base, joint.Transform
			end
		end
	end)

	local function track(player: Player)
		player.CharacterAdded:Connect(function(character)
			bind(player, character)
		end)
		if player.Character then
			task.spawn(bind, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(function(player)
		flyers[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return Pose
