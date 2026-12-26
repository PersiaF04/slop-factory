-- Gust Riding (#852), the server half: a Pull intent carries only the hold length; the server
-- reads its own clock, asks Rules whether a gust is passing, pays through `deps.pay` (the
-- Train gain path, so every multiplier still stacks) and sets GustCombo and GustPerfect for
-- the client. `sync` is the schedule the client draws: this server's seed and the next gust.
-- `Rules` is shared/Rules, passed in so the module loads under Lune like Rush.luau.

local Gusts = {}

function Gusts.new(
	config: any,
	Rules: any,
	deps: { seed: number, now: () -> number, pay: (any, any, number) -> () }
)
	local states: { [any]: any } = {}
	local gusts = {}

	-- One release: paid and returned, or nil and why when Rules rejects the hold.
	function gusts.pull(player: any, data: any, holdSeconds: number): (any, string?)
		local state = states[player] or { seed = deps.seed }
		states[player] = state
		local result, why = Rules.pull(config, state, holdSeconds, deps.now())
		if not result then
			return nil, why
		end
		deps.pay(player, data, result.multiplier)
		player:SetAttribute("GustCombo", result.combo)
		player:SetAttribute("GustPerfect", result.perfect)
		return result
	end

	function gusts.sync(): { seed: number, next: number }
		return { seed = deps.seed, next = Rules.nextGust(config, deps.seed, deps.now()) }
	end

	function gusts.forget(player: any)
		states[player] = nil
	end

	return gusts
end

return Gusts
