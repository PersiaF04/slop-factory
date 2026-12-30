--!strict
-- RaceRigs (#1902 R12): the rest of the field reads as hang gliders too — a
-- remote player's tier kite hangs welded over their replicated root, and a bot
-- (which has no body at all) gets a small glider riding its synced spline `u`,
-- tinted its own colour. Everything here is client-local: the roster rides the
-- MinigameSync remote's `racers` list, so no new replication path is needed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RaceRigs = {}

RaceRigs.SPAN = 11 -- the field's wing span, just under the local KITE_SPAN

local function hashHue(name: string): number
	local h = 0
	for i = 1, #name do
		h = (h * 31 + string.byte(name, i)) % 360
	end
	return h / 360
end

function RaceRigs.mount(_env: any, remotes: any, pad: BasePart)
	local S = require(ReplicatedStorage.Simulator.RaceTrack)
	local RaceTracks = require(ReplicatedStorage.Simulator.RaceTracks)
	local origin = S.origin(pad, CFrame)
	local trackP = table.clone(RaceTracks[1])
	trackP.points = {}
	for i, p in RaceTracks[1].points do
		local w = origin * Vector3.new(p.x, p.y, p.z)
		trackP.points[i] = { x = w.X, y = w.Y, z = w.Z }
	end
	local len = S.length(trackP)
	local me = Players.LocalPlayer

	local store = ReplicatedStorage:FindFirstChild("KiteMeshes")
	local tiersM = ReplicatedStorage.Simulator:FindFirstChild("KiteTiers")
	local tiers: any = nil
	if tiersM then -- optional game-side module: pcall-require like an asset probe
		local ok, KiteTiers = pcall(require, tiersM)
		if ok and type(KiteTiers) == "table" then
			tiers = (KiteTiers :: any).TIERS
		end
	end

	-- A wing model: the named tier mesh when the game ships KiteMeshes, else a
	-- flat wing part — every rig reads as a glider either way.
	local function wing(meshName: string?, colour: Color3?): Model
		local m: Model? = nil
		local src = meshName and store and store:FindFirstChild(meshName)
		if src and src:IsA("Model") then
			m = src:Clone() :: Model
		end
		if not m then
			local w = Instance.new("Model") :: Model
			local part = Instance.new("Part")
			part.Size = Vector3.new(10, 0.15, 2.4)
			part.Parent = w
			w.PrimaryPart = part
			m = w
		end
		local km = m :: Model
		pcall(function()
			local _, size = km:GetBoundingBox()
			local big = math.max(size.X, size.Y, size.Z)
			if big > RaceRigs.SPAN then
				km:ScaleTo(RaceRigs.SPAN / big)
			end
		end)
		for _, pt in km:GetDescendants() do
			if pt:IsA("BasePart") then
				-- Anchored here: a bot pivots its glider; peerRig unanchors when
				-- it welds the kite to a replicated root instead.
				pt.Anchored = true
				pt.CanCollide, pt.CanQuery, pt.CanTouch = false, false, false
				if colour then
					pt.Color = colour
				end
			end
		end
		return km
	end

	-- A remote player's rig: their tier kite + a bar welded massless over their
	-- replicated root; all inside their character so it dies with the rig.
	local peers: { [string]: any } = {} -- name -> { char, kite, bar }
	local function peerRig(name: string)
		local plr = Players:FindFirstChild(name)
		local char = plr and plr.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and root) then
			return
		end
		local cur = peers[name]
		if cur and cur.char == char and cur.kite.Parent then
			return -- already riding this character
		end
		if cur then
			cur.kite:Destroy()
			cur.bar:Destroy()
		end
		local mesh: string? = nil
		if tiers and plr then
			local KiteLocker = require(ReplicatedStorage.Simulator.KiteLocker)
			local tier = tiers[KiteLocker.tierIndex(tiers, plr:GetAttribute("Upgrade") or 0)]
			mesh = tier and tier.mesh
		end
		local kite = wing(mesh, nil)
		for _, pt in kite:GetDescendants() do
			if pt:IsA("BasePart") then
				pt.Anchored, pt.Massless = false, true
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = root, pt, pt
			end
		end
		kite:PivotTo((root :: BasePart).CFrame * CFrame.new(0, 5.5, -2))
		kite.Parent = char
		local bar = Instance.new("Part")
		bar.Name, bar.Size = "RaceBar", Vector3.new(1.9, 0.16, 0.16)
		bar.Anchored, bar.CanCollide, bar.Massless = false, false, true
		bar.CanQuery, bar.CanTouch = false, false
		bar.Color = Color3.fromRGB(70, 60, 55)
		bar.CFrame = (root :: BasePart).CFrame * CFrame.new(0, 1.9, -0.55)
		local bw = Instance.new("WeldConstraint")
		bw.Part0, bw.Part1, bw.Parent = root, bar, bar
		bar.Parent = char
		peers[name] = { char = char, kite = kite, bar = bar }
	end

	-- A bot's rig: an anchored glider model the frame loop pivots along its
	-- synced spline `u` — wing in the bot's colour over a bar and a dark body.
	local bots: { [string]: any } = {} -- name -> { model, u, target }
	local function botRig(name: string): Model
		local colour = Color3.fromHSV(hashHue(name), 0.55, 0.95)
		local m = Instance.new("Model")
		m.Name = "RaceBot_" .. name
		local kite = wing(nil, colour)
		kite:PivotTo(CFrame.new(0, 5.5, -2))
		kite.Parent = m
		local body = Instance.new("Part")
		body.Name, body.Size = "Body", Vector3.new(1.2, 2.2, 1.2)
		body.Color = Color3.fromHSV(hashHue(name), 0.4, 0.45)
		body.Anchored, body.CanCollide = true, false
		body.CanQuery, body.CanTouch = false, false
		body.Parent = m
		local bar = Instance.new("Part")
		bar.Name, bar.Size = "RaceBar", Vector3.new(1.9, 0.16, 0.16)
		bar.Anchored, bar.CanCollide = true, false
		bar.CanQuery, bar.CanTouch = false, false
		bar.Color = Color3.fromRGB(70, 60, 55)
		bar.CFrame = CFrame.new(0, 1.9, -0.55)
		bar.Parent = m
		m.PrimaryPart = body
		return m
	end

	local roster: { any } = {}
	local racing = false
	local function teardown()
		for _, r in peers do
			r.kite:Destroy()
			r.bar:Destroy()
		end
		peers = {}
		for _, b in bots do
			b.model:Destroy()
		end
		bots = {}
		roster = {}
	end
	remotes:WaitForChild("MinigameSync").OnClientEvent:Connect(function(state: any)
		if type(state) ~= "table" or state.id ~= "race" then
			return
		end
		racing = state.phase == "racing"
		if state.phase == "lobby" or state.phase == "count" or racing then
			if type(state.racers) == "table" then
				roster = state.racers
				local now = os.clock()
				for _, e in roster do
					if e.bot and e.u then
						-- The bot's exact spline u, tagged so the frame loop can
						-- extrapolate it forward between the ~1 s syncs.
						local b = bots[e.name]
						if not b then
							b = { model = botRig(e.name), u = e.u, at = now }
							b.model.Parent = workspace
							bots[e.name] = b
						end
						b.u, b.at = e.u, now -- the frame loop eases toward it
					end
				end
			end
		else
			teardown()
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		if not racing then
			return
		end
		local now = os.clock()
		for _, e in roster do
			if e.self or e.name == me.Name then
				continue -- RaceFly owns the local rig
			end
			if e.bot then
				local b = bots[e.name]
				if b then
					-- Free-run at cruising and ease toward the synced u, so the
					-- glider moves smoothly between the ~1 s roster updates.
					local target = b.u + (now - b.at) * S.speedOf(trackP) / len
					b.u += (target - b.u) * math.min(1, dt * 3)
					local f = S.frame(trackP, b.u % 1)
					local lane = (hashHue(e.name) * 7 % 3 - 1) * 3 -- -3, 0 or +3 studs off-centre
					local at = Vector3.new(f.at.x, f.at.y, f.at.z)
					local right = Vector3.new(f.right.x, f.right.y, f.right.z)
					local tan = Vector3.new(f.tan.x, f.tan.y, f.tan.z)
					local p = at + right * lane
					b.model:PivotTo(CFrame.lookAt(p, p + tan))
				end
			else
				peerRig(e.name)
			end
		end
	end)
end

return RaceRigs
