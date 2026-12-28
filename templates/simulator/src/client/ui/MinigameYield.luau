--!strict
-- MinigameYield (#1761 U4): one watcher for the minigame session attribute (shared/
-- MinigameSession.ATTR, set by the server while a session holds the player). The tour,
-- the onboarding hint and the toasts call `watch` and yield until it clears. The caller
-- passes the attribute name so the file stays spec-loadable (no game:GetService here).
--
--   local off = MinigameYield.watch(player, MinigameSession.ATTR, toasts.yield)

local MinigameYield = {}

-- Is the attribute holding a session id? Mirrors shared/MinigameSession.active: a set,
-- non-empty string.
function MinigameYield.active(player: any, attr: string): boolean
	local id = player:GetAttribute(attr)
	return type(id) == "string" and id ~= ""
end

-- fn(true) while a session holds the player, fn(false) when it clears; fires at once,
-- then on every attribute change. Returns the connection to disconnect on teardown.
function MinigameYield.watch(player: any, attr: string, fn: (active: boolean) -> ()): any
	local function ping()
		fn(MinigameYield.active(player, attr))
	end
	ping()
	return player:GetAttributeChangedSignal(attr):Connect(ping)
end

return MinigameYield
