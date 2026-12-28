--!strict
-- Critter Defence's client mount (#1611 Part 4b): enables the arena's DefenceJoin prompt
-- wherever it streams in and fires DefenceJoin on trigger, feeds DefenceSync to the HUD
-- strip, and sends DefenceNextWave on the GO early call. Placement and upgrading land in
-- Part 4c. Everything drawn is the server's; the client only sends intents.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DefenceView = {}

function DefenceView.mount(env: any, remotes: Instance, workspaceRoot: Instance)
	local Sim, Framework = ReplicatedStorage.Simulator, ReplicatedStorage.Framework
	local Theme: any, Slots, Defence, Rules =
		require(Sim.Theme), require(Sim.Slots), require(Sim.Defence), require(Sim.Rules)
	local Device, Fit = require(Framework.device.Device), require(Framework.device.Fit)
	local me = game:GetService("Players").LocalPlayer
	local joined = false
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
			return joined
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
			joined = true
		end
	end)
	sync.OnClientEvent:Connect(function(state)
		hud.render(state)
		drones.render(state)
		fx.render(state)
	end)
	return hud
end

return DefenceView
