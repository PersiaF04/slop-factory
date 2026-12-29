--!strict
-- Patchwork Climb's view (#1756 O4, #1800): the in-run HUD mounts on the Game layer —
-- PlazaHide hides the plaza HUD and the menu icons while a run's session attribute is
-- set — and ObbySync's server-only feed, { hud = ObbyStage.Hud | nil, mode? }, drives
-- render. A run's start draws the stage card, the clock and the pips; its close (a
-- finish, a fall-out, an exit or a drop) sends hud = nil and hides it all. Every
-- number is the server's; the client sends no obby intents.
local ObbyView = {}

function ObbyView.mount(env: any, remotes: any)
	local ObbyHud = require(script.Parent.ui.ObbyHud)
	local hud = ObbyHud.mount(ObbyHud.roblox(env))
	remotes:WaitForChild("ObbySync").OnClientEvent:Connect(function(state: any)
		if type(state) == "table" then
			hud.render(state.hud, state.mode)
		end
	end)
end

return ObbyView
