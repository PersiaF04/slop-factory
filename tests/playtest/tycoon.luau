--!strict
-- Scripted new player for the tycoon playtest (#295 part 7), through the real Rules: it builds the
-- free starter dropper, walks to the collector every COLLECT_EVERY seconds (no Auto Collect pass)
-- and builds the cheapest button on show as soon as it can. A collect is a reward; a build that
-- at least doubles the base's income (a big upgrade) is a wow. Like a new player it steps on each
-- new pad once before it can pay; the server jams that pad (Rules.jams), the comedy block's
-- funny fail, which the bot reports as "funny".
local Bot = {}
Bot.TICK = 1
Bot.COLLECT_EVERY = 10

-- The harness passes framework modules `f` and the template `t`.
function Bot.deps(f: any, t: any): any
	return {
		rules = t.Rules,
		economy = f.Economy.new(t.Config.currencies),
		rebirthCost = function(rebirths: number): number
			return f.Rebirth.cost(t.Config.rebirth, rebirths)
		end,
	}
end

function Bot.new(config: any, deps: any)
	local Rules, economy = deps.rules, deps.economy
	local data = Rules.defaults(config)
	local self = { data = data }
	local tried, lastJam = {}, nil

	local function cheapest(): any
		local best = nil
		for _, button in config.buttons do
			if
				Rules.available(config, data, button.id) and (not best or button.cost < best.cost)
			then
				best = button
			end
		end
		return best
	end

	local function rate(): number
		return Rules.perSecond(config, data) * Rules.multiplier(config, data, 0)
	end

	function self.step(_, now: number): { string }
		local events = {}
		Rules.tick(config, economy, "bot", data, now, Rules.multiplier(config, data, 0), false)
		if now % Bot.COLLECT_EVERY == 0 and Rules.collect(config, economy, "bot", data) > 0 then
			table.insert(events, "reward")
		end
		local button = cheapest()
		local before = rate()
		local bought, reason = false, nil
		if
			button and (not tried[button.id] or economy:balance(data, config.cash) >= button.cost)
		then
			tried[button.id] = true
			bought, reason = Rules.buy(config, economy, "bot", data, button.id)
		end
		if bought then
			table.insert(events, if before > 0 and rate() >= 2 * before then "wow" else "reward")
		elseif reason and reason ~= "not available" and Rules.jams(lastJam, now) then
			lastJam = now
			table.insert(events, "funny")
		end
		return events
	end

	-- Seconds to the next goal (the cheapest button, else the rebirth) at this pace, counting the
	-- collector, and the HUD's longer goal (the next rebirth).
	function self.goals(_): { next: number?, long: string? }
		local rebirth, button = deps.rebirthCost(data.rebirths), cheapest()
		local cost = if button then button.cost else rebirth
		local have = economy:balance(data, config.cash) + data.pending
		local next = if have >= cost then 0 elseif rate() > 0 then (cost - have) / rate() else nil
		local _, long = Rules.goals(config, data, rebirth, have, rate())
		return { next = next, long = long }
	end

	return self
end

return Bot
