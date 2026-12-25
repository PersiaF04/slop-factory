--!strict
-- Scripted new player for the grow playtest (#295 part 10), through the real Rules: onboarding's
-- grant buys a seed a bed; each second it harvests ripe beds (weather boosting mutations), sells
-- at the stand, expands or composts when it can, then buys the dearest seed in stock it can afford
-- for each empty bed. A sale is a reward; a mutated crop or a new expansion is a wow; tapping an
-- unripe bed (every FUMBLE_EVERY s at most) is the funny fail. The HUD's next goal is the
-- soonest ripe bed, or the restock when the shop is out and a bed is free.
local Bot = {}
Bot.TICK = 1
Bot.FUMBLE_EVERY = 30

function Bot.deps(f: any, t: any): any
	local seed = 295 -- the harness's LCG: the same in Lune and the engine place
	return {
		rules = t.Rules,
		economy = f.Economy.new(t.Config.currencies),
		random = function(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end,
	}
end

function Bot.new(config: any, deps: any)
	local Rules, economy = deps.rules, deps.economy
	local data = Rules.defaults(config)
	local amount = config.seeds[1].cost * config.slots -- onboarding's grant: a seed a bed
	economy:apply("bot", data, { currency = config.coins, amount = amount, reason = "Gameplay" })
	local self = { data = data, now = 0 }
	local lastFumble = -math.huge

	local function coins(): number
		return economy:balance(data, config.coins)
	end

	function self.step(_, now: number): { string }
		self.now = now
		local events = {}
		local weather = Rules.weather(config, now)
		-- A new player taps the first bed before it is ripe now and then: the comedy block's
		-- funny fail (the plant blows a raspberry), at most once every FUMBLE_EVERY seconds.
		local first = data.beds["1"]
		if first and Rules.progress(first, now) < 1 and now - lastFumble >= Bot.FUMBLE_EVERY then
			lastFumble = now
			if not Rules.harvest(config, data, 1, now, deps.random) then
				table.insert(events, "funny")
			end
		end
		for bed = 1, Rules.slots(config, data) do
			local crop =
				Rules.harvest(config, data, bed, now, deps.random, weather and weather.boost)
			if crop and crop.mutation then
				table.insert(events, "wow")
			end
		end
		if Rules.sell(config, economy, "bot", data) > 0 then
			table.insert(events, "reward")
		end
		if Rules.expand(config, economy, "bot", data) then
			table.insert(events, "purchase")
			table.insert(events, "wow")
		end
		Rules.addCompost(config, economy, "bot", data)
		for bed = 1, Rules.slots(config, data) do
			if not data.beds[tostring(bed)] then
				for i = #config.seeds, 1, -1 do
					local seed = config.seeds[i]
					if
						coins() >= seed.cost
						and Rules.buySeed(config, economy, "bot", data, seed.id, now)
					then
						Rules.plant(config, data, bed, seed.id, now)
						table.insert(events, "purchase")
						break
					end
				end
			end
		end
		return events
	end

	function self.goals(_): { next: number?, long: string? }
		local now, wait, free = self.now, math.huge, false
		for bed = 1, Rules.slots(config, data) do
			local planting = data.beds[tostring(bed)]
			if planting then
				wait = math.min(wait, planting.plantedAt + planting.growSeconds - now)
			else
				free = true
			end
		end
		if free then
			wait = math.min(wait, data.shop.restockAt - now)
		end
		-- The HUD's longer goal: the next expansion, then the next compost level.
		local expand, compost = Rules.expansionCost(config, data), Rules.compostCost(config, data)
		local long = if expand
			then `expand {expand}`
			elseif compost then `compost {compost}`
			else nil
		return { next = math.max(0, wait), long = long }
	end

	return self
end

return Bot
