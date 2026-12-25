--!strict
-- Scripted new player for the fighter playtest (#295 part 16), through the real Rules: trains
-- its stats in turn every cooldown, and once a technique is unlocked spends every other tick
-- hitting the raid boss solo; it buys the next gear when the coins cover it and ascends when
-- ready. Its goals are the HUD's (Rules.goals), timed at its own training and raid rates.
local Bot = {}
Bot.TICK = 0.5
Bot.GRANT_AT = 20 -- the server's onboarding rewardSeconds: the guarantee pays the first gear

function Bot.deps(f: any, t: any): any
	return { rules = t.Rules, economy = f.Economy.new(t.Config.currencies) }
end

function Bot.new(config: any, deps: any)
	local Rules, economy = deps.rules, deps.economy
	local data = Rules.defaults(config)
	local boss, ticks, clock = config.raids[1], 0, 0
	local health = boss.health
	local self = { data = data }

	local function damage(): number
		local best = 0
		for _, technique in Rules.techniques(config, data) do
			best = math.max(best, technique.damage)
		end
		return best
	end
	-- Share of ticks spent training: all of them until a technique opens the raid.
	local function trainShare(): number
		return if damage() > 0 then 0.5 else 1
	end
	local function pointsPerSecond(): number
		local per = config.train.gain * Rules.gearMultiplier(config, data)
		per *= Rules.ascendMultiplier(config, data)
		return per / math.max(Bot.TICK, config.train.cooldown) * trainShare()
	end
	local function coinsPerSecond(): number
		local dps = damage() / math.max(config.attack.cooldown, Bot.TICK) * (1 - trainShare())
		return if dps > 0 then boss.reward / (boss.health / dps) else 0
	end

	function self.step(_, now: number): { string }
		local events, before = {}, Rules.view(config, data)
		clock = now
		if now == Bot.GRANT_AT and data.currencies[config.coins] == 0 then
			local grant =
				{ currency = config.coins, amount = config.gear[1].cost, reason = "Gameplay" }
			economy:apply("bot", data, grant)
		end
		ticks += 1
		if trainShare() == 1 or ticks % 2 == 0 then
			local stat = config.stats[ticks % #config.stats + 1]
			local multiplier = Rules.gearMultiplier(config, data)
				* Rules.ascendMultiplier(config, data)
			if Rules.train(config, data, stat, now, multiplier) then
				table.insert(events, "reward")
			end
		else
			health -= damage() * Bot.TICK / math.max(config.attack.cooldown, Bot.TICK)
			if health <= 0 then
				health = boss.health
				economy:apply(
					"bot",
					data,
					{ currency = config.coins, amount = boss.reward, reason = "Raid" }
				)
				table.insert(events, "reward")
			end
		end
		local piece = config.gear[(data.gear or 0) + 1]
		if piece and Rules.buyGear(config, economy, "bot", data, piece.id) then
			table.insert(events, "reward")
			table.insert(events, "purchase")
		end
		if Rules.goals(config, data).next.name == config.ascension.name then
			Rules.ascend(config, data)
		end
		local moments = Rules.moments(before, Rules.view(config, data))
		if moments.unlocked or moments.rankUp or moments.ascended then
			table.insert(events, "wow")
		end
		return events
	end

	-- Seconds to the HUD's next goal at the bot's own rates, and the HUD's longer goal.
	function self.goals(_): { next: number?, long: string? }
		local goals = Rules.goals(config, data)
		local goal, seconds = goals.next, 0
		local isGear = false
		for _, piece in config.gear do
			isGear = isGear or piece.name == goal.name
		end
		local left = goal.need - goal.have
		if isGear and not data.gear and clock < Bot.GRANT_AT then
			seconds = Bot.GRANT_AT - clock -- onboarding's guarantee is on its way
		elseif isGear then
			local rate = coinsPerSecond()
			seconds = if rate > 0 then left / rate else math.huge
		elseif goal.stat then
			seconds = left / (pointsPerSecond() / #config.stats)
		else
			seconds = left / pointsPerSecond()
		end
		return { next = seconds, long = goals.long and goals.long.name }
	end

	return self
end

return Bot
