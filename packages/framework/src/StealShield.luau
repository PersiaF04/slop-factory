--!strict
-- Protected window after a steal: once a player's base is robbed it can't be robbed again
-- for `seconds`, so one player is never farmed by a whole server. Session state on the
-- server, not saved; times come from the server clock (os.clock), never from a client.

export type Options = { seconds: number }

local StealShield = {}

function StealShield.new(options: Options)
	assert(options.seconds >= 0, "shield seconds must not be negative")
	local shieldEnds: { [any]: number } = {}
	local self = {}

	-- Call when a steal from `victim` completes.
	function self.stolen(victim: any, now: number)
		shieldEnds[victim] = now + options.seconds
	end

	function self.protected(victim: any, now: number): boolean
		local ends = shieldEnds[victim]
		return ends ~= nil and now < ends
	end

	-- Seconds left on the shield, for the HUD.
	function self.remaining(victim: any, now: number): number
		return math.max(0, (shieldEnds[victim] or 0) - now)
	end

	-- Call from PlayerRemoving.
	function self.forget(player: any)
		shieldEnds[player] = nil
	end

	return self
end

return StealShield
