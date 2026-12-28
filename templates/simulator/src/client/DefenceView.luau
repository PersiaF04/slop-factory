--!strict
-- Critter Defence's client mount (#1611 Part 4b): enables the arena's DefenceJoin prompt
-- wherever it streams in and fires DefenceJoin on trigger, feeds DefenceSync to the HUD
-- strip, and sends DefenceNextWave on the GO early call. Placement and upgrading land in
-- Part 4c. Everything drawn is the server's; the client only sends intents.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefenceSession = require("./DefenceSession")

local DefenceView = {}

function DefenceView.mount(env: any, remotes: Instance, workspaceRoot: Instance)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme: any, Slots, Defence, Rules =
		require(Sim.Theme), require(Sim.Slots), require(Sim.Defence), require(Sim.Rules)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local me = game:GetService("Players").LocalPlayer
	local session = DefenceSession.new(me)
	local join: RemoteEvent = remotes:WaitForChild("DefenceJoin") :: RemoteEvent
	local nextWave: RemoteEvent = remotes:WaitForChild("DefenceNextWave") :: RemoteEvent
	local sync: RemoteEvent = remotes:WaitForChild("DefenceSync") :: RemoteEvent
	local hud = require(script.Parent.ui.DefenceHud).mount({
		rbx = env.rbx,
		Theme = Theme,
		tokens = Theme.base,
		motion = env.motion,
		phone = Device.read().smallScreen,
		Fit = Fit,
		slot = Slots.defenceBar,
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
	-- The drones lane (#1611): pooled client models draw the server's march off the same push,
	-- and the feel layer reads its diffs for flashes, volleys, pops, sounds and shake.
	local drones = require(script.Parent.DefenceDrones).mount(env, {
		rbx = env.rbx,
		parent = workspaceRoot,
		layout = require(Sim.DefenceLayout),
	})
	local Sfx = require(Framework.Sfx)
	local soundService = game:GetService("SoundService")
	local fx = require(script.Parent.DefenceFx).mount(env, {
		rbx = env.rbx,
		parent = workspaceRoot,
		layout = require(Sim.DefenceLayout),
		towerSpec = Defence.TOWERS,
		isBoss = Defence.isBoss,
		camera = env.camera,
		sfx = function(cue: string)
			return Sfx.id(function(name)
				return soundService:GetAttribute(name)
			end, cue)
		end,
		adornee = drones.body,
		fx = env.fx, -- the shared FxPool holds the burst and Highlight budget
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
	local floor: BasePart? = nil
	local function inArena(): boolean -- off the island (or its y band) ends the strip
		if not floor then
			local arena = workspaceRoot:FindFirstChild("DefenceArena")
			floor = arena and arena:FindFirstChild("Floor") :: BasePart?
		end
		local rootPart = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not floor or not rootPart then
			return true -- arena or character not streamed yet: don't flicker
		end
		local f = floor :: BasePart -- the guard above rules nil out; old luau-lsp won't narrow the upvalue
		local d = (rootPart :: BasePart).Position - f.Position
		local r = f.Size.Y / 2 + 14 -- the island's rim plus its pad lip
		return d.X * d.X + d.Z * d.Z <= r * r and math.abs(d.Y) < 12
	end
	sync.OnClientEvent:Connect(function(state)
		session.near(inArena())
		hud.render(state) -- draws this frame, including the held/lost line on done
		drones.render(state)
		fx.render(state)
		session.see(state) -- then ends membership the snapshot reports over
	end)
	me.CharacterAdded:Connect(function()
		session.reset()
		hud.render(nil)
	end)
	return hud
end

return DefenceView
