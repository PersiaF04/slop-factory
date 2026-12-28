--!strict
-- Critter Defence's client mount (#1611 Part 4b): enables the arena's DefenceJoin prompt
-- wherever it streams in and fires DefenceJoin on trigger, feeds DefenceSync to the edge
-- HUD, and sends DefenceNextWave on the GO early call. Placement and upgrading land in
-- Part 4c. Everything drawn is the server's; the client only sends intents.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefenceSession = require("./DefenceSession")

local DefenceView = {}

function DefenceView.mount(env: any, remotes: Instance, workspaceRoot: Instance)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme: any, Slots, Defence, Rules =
		require(Sim.Theme), require(Sim.Slots), require(Sim.Defence), require(Sim.Rules)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local Layout, Tour = require(Sim.DefenceLayout), require(Sim.Tour)
	local me = game:GetService("Players").LocalPlayer
	local session = DefenceSession.new(me)
	local join: RemoteEvent = remotes:WaitForChild("DefenceJoin") :: RemoteEvent
	local nextWave: RemoteEvent = remotes:WaitForChild("DefenceNextWave") :: RemoteEvent
	local sync: RemoteEvent = remotes:WaitForChild("DefenceSync") :: RemoteEvent
	-- The pace remotes land with a server lane; the HUD's chips stay hidden until they do.
	local speedRemote = remotes:FindFirstChild("DefenceSpeed") :: RemoteEvent?
	local skipRemote = remotes:FindFirstChild("DefenceSkip") :: RemoteEvent?
	local hud = require(script.Parent.ui.DefenceHud).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slots = {
			lives = Slots.defenceLives,
			wave = Slots.defenceWave,
			next = Slots.defenceNext,
			pace = Slots.defencePace,
			boss = Slots.defenceBoss,
		},
		bonus = Defence.NEXT_WAVE_BONUS,
		preview = Defence.spawnList,
		speed = speedRemote and function()
			speedRemote:FireServer()
		end,
		skip = skipRemote and function()
			skipRemote:FireServer()
		end,
		layer = env.layers.get("HUD"),
		text = Defence.TEXT,
		fmt = Rules.abbreviate,
		me = me,
		send = function()
			nextWave:FireServer()
		end,
		tap = function(button: any, fn: () -> ())
			button.Activated:Connect(fn)
		end,
		joined = function()
			return session.inRun()
		end,
	})
	-- The tutorial overlay (redesign brief, 12-28): DefenceSync's `step` picks a line and
	-- an arrow at the real control — a build pad (world, projected), the tray, or the GO.
	local arena: Instance? = nil
	local function arenaModel(): Model? -- the island, wherever the world lane built it
		arena = arena or workspaceRoot:FindFirstChild("DefenceArena") :: Model?
		return arena :: Model?
	end
	local function padPos(): Vector3? -- the build pad nearest the character
		local model, rootPart =
			arenaModel(), me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not model or not rootPart then
			return nil
		end
		local at = (rootPart :: BasePart).Position
		local best, bestD = nil :: Vector3?, math.huge
		local function nearer(p: Vector3)
			local d2 = (p - at).Magnitude
			if d2 < bestD then
				best, bestD = p, d2
			end
		end
		for _, inst in model:GetDescendants() do -- the world lane's named pads win
			if inst:IsA("BasePart") and string.match(inst.Name, "^DefencePad%d+$") then
				nearer(inst.Position)
			end
		end
		if not best then -- else the layout contract's pads, plateau-local off the board's box
			local cf, size = (model :: Model):GetBoundingBox()
			for _, pad in Layout.PADS do
				nearer(cf.Position + Vector3.new(pad.x, size.Y / 2, pad.z))
			end
		end
		return best
	end
	local tutor = require(script.Parent.ui.DefenceTutor).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slot = Slots.defenceTutor,
		layer = env.layers.get("HUD"),
		text = Defence.TEXT.tutorial,
		place = Tour.place,
		aim = {
			go = hud.aim.go,
			wave = hud.aim.wave,
			tray = function() -- Part 4c's tower tray, once that lane lands it
				return env.layers.get("HUD"):FindFirstChild("DefenceTray", true)
			end,
			pad = padPos,
		},
		project = function(pos: Vector3): (number, number, boolean)
			local cam = workspace.CurrentCamera
			if not cam then
				return 0, 0, false
			end
			local p, on = cam:WorldToViewportPoint(pos)
			return p.X, p.Y, on
		end,
		onFrame = function(fn: () -> ())
			return game:GetService("RunService").RenderStepped:Connect(fn)
		end,
	})
	-- The prompt ships Enabled=false (Part 3); enable ours wherever it streams in.
	local function promptOn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == "DefenceJoin" then
			inst.Enabled = true
		end
	end
	for _, inst in workspaceRoot:GetDescendants() do
		promptOn(inst)
	end
	workspaceRoot.DescendantAdded:Connect(promptOn)
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		if prompt.Name == "DefenceJoin" then
			join:FireServer()
			session.hit()
		end
	end)
	local function inArena(): boolean -- off the board (or its y band) ends the strip
		local model = arenaModel()
		local rootPart = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not model or not rootPart then
			return true -- arena or character not streamed yet: don't flicker
		end
		-- The model's bounding box reads whatever arena is built, today's island or the
		-- redesign's plateau: half its footprint plus a lip for the pad and ramp.
		local cf, size = model:GetBoundingBox()
		local d = (rootPart :: BasePart).Position - cf.Position
		local r = math.max(size.X, size.Z) / 2 + 14
		return d.X * d.X + d.Z * d.Z <= r * r and math.abs(d.Y) < 24
	end
	sync.OnClientEvent:Connect(function(state)
		session.near(inArena())
		hud.render(state) -- draws this frame, including the held/lost line on done
		session.see(state) -- then ends membership the snapshot reports over
		tutor.render(state and state.step) -- the tutorial line + arrow for this frame
	end)
	me.CharacterAdded:Connect(function()
		session.reset()
		hud.render(nil)
		tutor.render(nil)
	end)
	return hud
end

return DefenceView
