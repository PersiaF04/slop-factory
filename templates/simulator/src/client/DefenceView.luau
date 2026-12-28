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
	local Gate = require(script.Parent.DefenceGate)
	local me = game:GetService("Players").LocalPlayer
	local gate = Gate.new({ clock = os.clock })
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
			return gate.visible()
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
			gate.join()
		end
	end)
	-- The run gate: out when the run ends, when the player strays from the island, and on
	-- respawn (#1699's joined-only gate leaked other players' runs onto every screen).
	local arena = workspaceRoot:WaitForChild("DefenceArena") :: PVInstance
	local function nearArena(): boolean?
		local char = me.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		return root and (root.Position - arena:GetPivot().Position).Magnitude < 260
	end
	me.CharacterAdded:Connect(function()
		gate.respawn()
	end)
	sync.OnClientEvent:Connect(function(state)
		gate.sync(state, nearArena())
		hud.render(state)
	end)
	return hud
end

return DefenceView
