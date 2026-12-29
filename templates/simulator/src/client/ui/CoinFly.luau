--!strict
-- CoinFly (#1138, change 7 of #1131): a server-granted reward bursts into 4-8 pooled paper
-- coins that scatter (Motion `scatter`, Quad Out) and arc into their currency's Counter (`fly`,
-- Quad In), 20-50 ms apart (shared/CoinBurst). The counter holds its number while they fly;
-- grants that land mid-flight join it, and the last coin pulses the counter 1.15 -> 1 and
-- counts up to the server's latest balance. Under reduced motion or Effects: Lite nothing flies
-- and the HUD's own refresh updates the number in place. Client-only: the server already paid.
--
--   env.coinFly = CoinFly.new(env', { counters = pills, have = have })
--   env.coinFly.gain("Gems", now - last)       -- from the leaderstats change
--   if not env.coinFly.held(currency) then counter.set(have(currency)) end

local CoinFly = {}

export type Env = {
	fx: any, -- env.fx: FxPool (coins, BUDGET.coins)
	motion: any, -- env.motion: the reduced-motion / Lite gate
	delay: (number, () -> ()) -> (), -- task.delay
	rules: any, -- shared/CoinBurst
	from: () -> any, -- Vector2 screen px a reward bursts from (the FX layer's centre)
	disc: (currency: string) -> string, -- the coins' paper colour (the medallion's chit hex)
	inRun: (() -> boolean)?, -- a minigame session holds fly-ins for its close (#1917)
}

export type Opts = {
	counters: { [string]: any }, -- currency -> client/ui/Counter
	have: (currency: string) -> number, -- the replicated (server) balance
}

function CoinFly.new(env: Env, o: Opts)
	local flights: { [string]: any } = {}
	local waiting: { [string]: number } = {} -- session-held grants (#1917)
	local fly = {}

	-- True while `currency`'s coins are up: the counter's number is CoinFly's to settle.
	function fly.held(currency: string): boolean
		local flight = flights[currency]
		return flight ~= nil and flight.up()
	end

	-- The server granted `amount` of `currency` (a balance rise that isn't a Train tap).
	function fly.gain(currency: string, amount: number)
		-- A session's HUD is hidden — the counter's anchor reads top-left and the
		-- flight flashes there (#1917). Hold the grant; flush() on "closed" flies it.
		if env.inRun and env.inRun() then
			waiting[currency] = (waiting[currency] or 0) + amount
			return
		end
		local counter, n = o.counters[currency], env.rules.count(amount)
		if not counter or n == 0 or not counter.frame.Visible or not env.motion.enabled() then
			return -- no burst: the HUD's refresh sets the number in place
		end
		local flight = flights[currency] or env.rules.new()
		flights[currency] = flight
		local go, id = flight.begin()
		if not go then
			return -- coins are up: this grant rides them, the landing counts it
		end
		local function land()
			if flight.land(id) then
				counter.set(o.have(currency), true)
			end
		end
		env.fx.coins(env.from(), counter.anchor(), {
			count = n,
			gap = env.rules.gap(n),
			disc = env.disc(currency),
			done = land,
		})
		env.delay(env.rules.HOLD, land) -- a lost tween never strands the number
	end

	-- The session closed: held grants fly now that the counters show again.
	function fly.flush()
		for currency, amount in waiting do
			waiting[currency] = nil
			fly.gain(currency, amount)
		end
	end

	return table.freeze(fly)
end

return table.freeze(CoinFly)
