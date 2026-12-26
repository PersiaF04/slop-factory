-- MEGA HURRICANE (#888, spec `hurricane`): the server's storm clock. A storm starts a rolled
-- calm (Rules.hurricaneGap) after the last one ends; on start it lifts everyone and rains
-- storm eggs, and while on the gain path adds its boost. skip() (the Skip the Wait product)
-- starts the next storm now, or right after the one running. Deps keep it Lune-testable.
local Hurricane = {}

export type Deps = {
	roll: () -> number, -- server RNG in [0, 1)
	publish: (at: number, ends: number) -> (), -- workspace HurricaneAt / HurricaneEnds
	start: () -> (), -- a storm begins (the world lifts everyone, floats storm eggs)
	finish: () -> (), -- a storm ends
}

function Hurricane.new(config: any, rules: any, deps: Deps, now: number)
	local h = rules.hurricane(config)
	local self = { on = false }
	local at = now + rules.hurricaneGap(config, deps.roll())
	local queued = 0 -- Skip the Wait purchases still owed a storm
	deps.publish(at, at + h.lasts)

	local function begin(t: number)
		if not self.on and rules.hurricanePhase(config, at, t) == "on" then
			self.on = true
			deps.start()
		end
	end

	function self.tick(t: number)
		if rules.hurricanePhase(config, at, t) == "over" then
			self.on = false
			deps.finish()
			local calm = if queued > 0 then 0 else rules.hurricaneGap(config, deps.roll())
			at, queued = at + h.lasts + calm, math.max(0, queued - 1)
			deps.publish(at, at + h.lasts)
		end
		begin(t) -- a queued storm starts in the same tick the last one ends
	end

	-- Starts the next storm now (no warning: someone paid to skip it), or queues one more
	-- right after the storm that is running; every purchase gets its own storm.
	function self.skip(t: number)
		if self.on then
			queued += 1
		else
			at = t
			deps.publish(at, at + h.lasts)
		end
	end

	-- The Breeze bonus the gain path adds (the `event` source): the storm's boost while on.
	function self.bonus(): number
		return if self.on then h.boost else 0
	end

	function self.at(): number
		return at
	end

	return self
end

return Hurricane
