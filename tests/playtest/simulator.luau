--!strict
-- Scripted new player for the playtest bar (framework Playtest, #295 part 2): taps Train every
-- cooldown, buys the training upgrade the goal rail leads with, hatches and equips pets, and
-- flies to the next zone once it can buy it, all through the real Rules. Framework pieces come from the caller: `economy`, `inventory`, `roll` (server
-- RNG, returns a collectible) and `total` (Multipliers.total).
local Rules = require("../../templates/simulator/src/shared/Rules")

local Bot = {}

function Bot.new(config: any, deps: any)
	local economy, inventory, roll = deps.economy, deps.inventory, deps.roll
	local data = Rules.defaults(config)
	local zone = 1
	local self = { data = data }

	local function rate(): number
		local stack = Rules.stack(config, data, inventory:bonuses(data), 0)
		local gain = Rules.trainGain(config, config.zones[zone].id, deps.total(stack))
		return gain / config.train.cooldown
	end

	function self.step(_, _now: number): { string }
		local events = {}
		local gain = rate() * config.train.cooldown
		economy:apply(
			"bot",
			data,
			{ currency = config.train.currency, amount = gain, reason = "Gameplay" }
		)
		table.insert(events, "reward")
		if Rules.buyUpgrade(config, economy, "bot", data) and Rules.isMilestone(data.upgrade) then
			table.insert(events, "wow")
		end
		local nextZone = config.zones[zone + 1]
		if nextZone and Rules.unlockZone(config, economy, "bot", data, nextZone.id) then
			zone += 1
			table.insert(events, "wow")
		end
		local pet
		local uid = Rules.hatch(config, economy, inventory, "bot", data, function()
			pet = roll()
			return pet.id
		end)
		if uid then
			inventory:setEquipped(data, uid, true)
			if pet.rarity ~= config.collection.rarities[1].name then
				table.insert(events, "wow")
			end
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
