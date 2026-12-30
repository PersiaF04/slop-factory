--!strict
-- Patchwork Climb's client mount (#1756): owns the ObbySync feed — the Game-layer ObbyHud
-- plus the checkpoint toast and the fall cover (ui/ObbyToast) — and the first climb's
-- coach marks and result card (ObbyTutor). The server owns the run; this only draws it.
local ObbyView = {}

function ObbyView.mount(env: any, remotes: any)
	local ui = script.Parent.ui
	local hud = require(ui.ObbyHud).mount(require(ui.ObbyHud).roblox(env))
	local feel = require(ui.ObbyToast).mount(require(ui.ObbyToast).roblox(env));
	(remotes:WaitForChild("ObbySync") :: RemoteEvent).OnClientEvent:Connect(function(state)
		hud.render(if state then state.hud else nil)
		feel.render(state)
	end)
	env.player.CharacterAdded:Connect(feel.respawn) -- the new character lifts the ink
	require(script.Parent.ObbyTutor).mount(env, remotes)
end

return ObbyView
