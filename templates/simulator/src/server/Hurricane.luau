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
	local queued = false
	deps.publish(at, at + h.lasts)

	function self.tick(t: number)
		local phase = rules.hurricanePhase(config, at, t)
		if phase == "on" and not self.on then
			self.on = true
			deps.start()
		elseif phase == "over" then
			self.on = false
			deps.finish()
			local calm = if queued then 0 else rules.hurricaneGap(config, deps.roll())
			at, queued = at + h.lasts + calm, false
			deps.publish(at, at + h.lasts)
		end
	end

	-- Starts the next storm now (no warning: someone paid to skip it), or queues one right
	-- after the storm that is running.
	function self.skip(t: number)
		if self.on then
			queued = true
		else
			at = t
			deps.publish(at, at + h.lasts)
		end
	end

	function self.at(): number
		return at
	end

	return self
end

return Hurricane
