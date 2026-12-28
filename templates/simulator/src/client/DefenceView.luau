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
	-- The drones lane (#1611): pooled client models draw the server's march off the same push,
	-- and the feel layer reads its diffs for flashes, volleys, pops, sounds and shake.
	local drones = require(script.Parent.DefenceDrones).mount(env, {
		rbx = env.rbx,
		parent = workspaceRoot,
		layout = require(Sim.DefenceLayout),
		models = ReplicatedStorage:FindFirstChild("DroneMeshes"), -- the Blender critters, if shipped
	})
	local Sfx = require(Framework.Sfx)
	local soundService = game:GetService("SoundService")
	local fx = require(script.Parent.DefenceFx).mount(env, {
		rbx = env.rbx,
		parent = workspaceRoot,
		fx = env.fx,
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
	local arena: Instance? = nil
	local function inArena(): boolean -- off the board (or its y band) ends the strip
		arena = arena or workspaceRoot:FindFirstChild("DefenceArena") :: Model?
		local rootPart = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not arena or not rootPart then
			return true -- arena or character not streamed yet: don't flicker
		end
		-- The model's bounding box reads whatever arena is built, today's island or the
		-- redesign's plateau: half its footprint plus a lip for the pad and ramp.
		local cf, size = (arena :: Model):GetBoundingBox()
		local d = (rootPart :: BasePart).Position - cf.Position
		local r = math.max(size.X, size.Z) / 2 + 14
		return d.X * d.X + d.Z * d.Z <= r * r and math.abs(d.Y) < 24
	end
	sync.OnClientEvent:Connect(function(wire)
		local state = require(Sim.DefenceKeys).decode(wire, me)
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
