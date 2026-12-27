--!strict
-- PadTaps (#1195): gamepad navigation's analytics. The client sends a PadNav intent when a menu
-- card opens under the gamepad ("open") or closes on B ("back"), and the server logs PadCardOpened
-- or PadBackClosed. A player's first intent in a session also logs PadNavStarted, the funnel's
-- top: how many play on a pad at all. Each kind logs at most once per COOLDOWN per player, and
-- `leave` forgets the player. It grants nothing; the client is trusted only to name the kind.
--
--   local pads = PadTaps.new({ analytics = analytics, clock = os.clock })
--   remote("PadNav", { "enum(open|back)" }, pads.tap)
--   Players.PlayerRemoving:Connect(pads.leave)

local PadTaps = {}

PadTaps.COOLDOWN = 2 -- seconds between two logged intents of one kind by one player
PadTaps.KINDS = table.freeze({ open = true, back = true }) -- shared/PadNav.EVENTS

export type Deps = {
	analytics: any, -- framework Analytics: custom(player, name, value)
	clock: () -> number,
}

function PadTaps.new(deps: Deps)
	local last: { [any]: { [string]: number } } = {}
	local self = {}

	-- One PadNav intent; true when it was logged.
	function self.tap(player: any, _data: any, kind: string): boolean
		if not PadTaps.KINDS[kind] then
			return false
		end
		local mine = last[player]
		if not mine then
			mine = {}
			last[player] = mine
			deps.analytics.custom(player, "PadNavStarted", 1)
		end
		local now = deps.clock()
		if mine[kind] and now - mine[kind] < PadTaps.COOLDOWN then
			return false
		end
		mine[kind] = now
		if kind == "open" then -- literal names: tests/AnalyticsEvents checks them
			deps.analytics.custom(player, "PadCardOpened", 1)
		else
			deps.analytics.custom(player, "PadBackClosed", 1)
		end
		return true
	end

	function self.leave(player: any)
		last[player] = nil
	end

	return self
end

return table.freeze(PadTaps)
