--!strict
-- "Go AFK" (#972): when spec publish.afkPlaceId names the island place, the AFK Cloud's
-- pad in the main game grows a proximity prompt offering the hop — TeleportAsync to the
-- island, so AFK is a place players choose, not a door they fall through. Deps are
-- injected so specs run it under Lune.
local GoAfk = {}

export type Deps = {
	rbx: any, -- Instance/Enum
	teleport: (placeId: number, player: Player) -> (),
}

function GoAfk.offer(deps: Deps, pad: any, placeId: number, object: string, action: string): any
	local rbx = deps.rbx
	local prompt = rbx.Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.ActionText = object, action
	prompt.RequiresLineOfSight, prompt.MaxActivationDistance = false, 14
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = rbx.Enum.KeyCode.E, rbx.Enum.KeyCode.ButtonX
	prompt.Triggered:Connect(function(player)
		deps.teleport(placeId, player)
	end)
	prompt.Parent = pad
	return prompt
end

return GoAfk
