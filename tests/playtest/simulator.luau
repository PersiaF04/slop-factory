--!strict
-- Scripted new player for the playtest bar (framework Playtest, #295 part 2): taps Train every
-- cooldown, buys the training upgrade the goal rail leads with, hatches and equips pets (an egg tapped too early fumbles, a funny fail), and
-- flies to the next zone once it can buy it, all through the real Rules. Everything comes from the caller (Harness): the template's `rules`, `economy`,
-- `inventory`, `roll` (server RNG, returns a collectible) and `total` (Multipliers.total).

local Bot = {}

function Bot.new(config: any, deps: any)
	local Rules, economy, inventory, roll = deps.rules, deps.economy, deps.inventory, deps.roll
	local data = Rules.defaults(config)
	local egg1 = Rules.eggs(config)[1]
	local zone = 1
	local lastFumble: number?
	local self = { data = data }

	local function rate(): number
		local stack = Rules.stack(config, data, inventory:bonuses(data), 0)
		local gain = Rules.trainGain(config, config.zones[zone].id, deps.total(stack))
		return gain / config.train.cooldown
	end

	function self.step(_, now: number): { string }
		local events = {}
		local gain = rate() * config.train.cooldown
		economy:apply(
			"bot",
			data,
			{ currency = config.train.currency, amount = gain, reason = "Gameplay" }
		)
		table.insert(events, "reward")
		local nextZone = config.zones[zone + 1]
		local savingForZone = nextZone ~= nil and (data.hatched or 0) > 0
		local upCost = Rules.upgradeCost(config, data.upgrade or 0)
		local bought = false
		if
			(not savingForZone or upCost < nextZone.cost * 0.12)
			and Rules.buyUpgrade(config, economy, "bot", data)
		then
			bought = true
			if Rules.isMilestone(data.upgrade) then
				table.insert(events, "wow")
			end
		end
		if nextZone and Rules.unlockZone(config, economy, "bot", data, nextZone.id) then
			zone, bought = zone + 1, true
			table.insert(events, "wow")
			table.insert(events, "zone")
		end
		local eggCost = Rules.eggCost(config, egg1, data)
		if not savingForZone or eggCost < nextZone.cost * 0.12 then
			local pet
			local uid, why = Rules.hatch(config, economy, inventory, "bot", data, function()
				pet = roll()
				return pet.id
			end, eggCost)
			if not uid and Rules.fumbles(why, lastFumble, now) then
				lastFumble = now -- tapped the egg too early: the comedy block's funny fail
				table.insert(events, "funny")
			elseif uid then
				inventory:setEquipped(data, uid, true)
				bought = true
				if pet.rarity ~= config.collection.rarities[1].name then
					table.insert(events, "wow")
				end
				table.insert(events, "hatch")
			end
		end
		if bought then
			table.insert(events, "purchase") -- an upgrade, a zone or an egg
		end
		return events
	end

	-- Seconds of training to the cheapest next purchase, and the zone (or rebirth) beyond it.
	function self.goals(_): { next: number?, long: string? }
		local balance = economy:balance(data, config.train.currency)
		local nextZone = config.zones[zone + 1]
		local costs = { if nextZone then nextZone.cost else config.rebirth.baseCost }
		table.insert(costs, Rules.upgradeCost(config, data.upgrade))
		if inventory:count(data) < inventory.capacity then
			table.insert(costs, config.egg.cost)
		end
		local cheapest = math.min(table.unpack(costs))
		local long = if nextZone then nextZone.name else "Rebirth"
		return { next = math.max(0, cheapest - balance) / rate(), long = long }
	end

	return self
end

return Bot
