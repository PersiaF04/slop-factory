-- Patchwork Climb (#1800 O4): the server's ObbySync carries the run's hud feed —
-- stage, checkpoint pips, the live clock and Falls — drawn on the Game layer.
-- Moved out of init.client.luau (#1756 split): init mounts it with env.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Simulator.Config)
local Rules = require(ReplicatedStorage.Simulator.Rules)

local ObbyView = {}

function ObbyView.mount(env: any)
	if not Rules.minigames(Config).obby then
		return
	end
	local ui, remotes = script.Parent.ui, env.remotes
	local obbyHud = require(ui.ObbyHud).mount(require(ui.ObbyHud).roblox(env))
	local obbySync = remotes:WaitForChild("ObbySync") :: RemoteEvent
	obbySync.OnClientEvent:Connect(function(state: any)
		obbyHud.render(if state then state.hud else nil)
	end)
	require(script.Parent.ObbyTutor).mount(env, remotes) -- the first climb's coach marks and card
end

return ObbyView
