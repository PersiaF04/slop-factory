--!strict
-- Teleport hops (#1756): TeleportAsync can refuse a hop — a full server, a closed place, a
-- hiccup — and a bare pcall only warned, so a tapped portal quietly did nothing. A hop now
-- retries with a doubling wait, and when the last attempt still fails the caller's `notice`
-- says so (the Hooks "nudge" toast in play). A hop only moves a player; it writes no state.
-- Deps are injected so specs run it under Lune.
local Teleport = {}

Teleport.RETRIES = 3 -- attempts after the first: four tries in all, then it gives up
Teleport.DELAY = 2 -- seconds before the first retry; it doubles each time: 2, 4, 8
Teleport.SHOW = 8 -- seconds the failure nudge stays up
Teleport.TEXT = table.freeze({
	failed = "That hop didn't land — try again",
})

export type Deps = {
	service: any, -- TeleportService; a fake in specs
	wait: (seconds: number) -> (),
	warn: (text: string) -> (),
	notice: (player: Player, text: string, seconds: number) -> (),
}

-- One hop: try, retry after each doubling wait, then tell the player it fell short.
function Teleport.new(deps: Deps): (placeId: number, player: Player) -> ()
	return function(placeId: number, player: Player)
		for attempt = 0, Teleport.RETRIES do
			local ok, err = pcall(function()
				deps.service:TeleportAsync(placeId, { player })
			end)
			if ok then
				return
			end
			deps.warn(`teleport to {placeId} failed: {err}`)
			if attempt < Teleport.RETRIES then
				deps.wait(Teleport.DELAY * 2 ^ attempt)
			end
		end
		deps.notice(player, Teleport.TEXT.failed, Teleport.SHOW)
	end
end

return table.freeze(Teleport)
