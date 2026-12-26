--!strict
-- Heroic Critter Egg (#981) on the server: while the event runs, a code-built egg sells one
-- hatch for `egg.cost` or three for `egg.triple` of the event currency. Only earned currency
-- buys it, never Robux. Rolls use EventEgg's pity (data.eventPity), and each critter stores its
-- power (its multiplier x the best owned) on its inventory item. Deps are injected so specs run
-- under Lune; the odds are Config.event.egg, which clients read for the odds panel.
local CritterEgg = {}

CritterEgg.TEXT = { one = "Hatch for %s %s", three = "Hatch 3 for %s %s" }

export type Deps = {
	economy: any,
	inventory: any,
	on: () -> boolean, -- Rules.event for this place, now
	random: () -> number, -- server RNG in [0, 1)
	held: (player: any, uid: string) -> boolean, -- a pet in an open trade
	hatched: (player: any, data: any, id: string) -> (), -- toasts and quests, per critter
	sync: (player: any, data: any) -> (), -- the inventory copy, once per buy
}

function CritterEgg.new(config: any, Rules: any, EventEgg: any, deps: Deps)
	local egg, currency = EventEgg.spec(config), config.event.currency
	local self = {}

	-- One hatch, or three (each charged its share of `triple`) when the player can afford the
	-- whole buy. Returns the hatched critter ids; none outside the event.
	function self.hatch(player: any, data: any, triple: boolean): { string }
		local count, total = if triple then 3 else 1, if triple then egg.triple else egg.cost
		local got = {}
		if not deps.on() or not deps.economy:canAfford(data, currency, total) then
			return got
		end
		local share = total // count
		for index = 1, count do
			local critter, pity = EventEgg.hatch(egg, data.eventPity or 0, deps.random)
			local power = EventEgg.power(critter, EventEgg.best(config, data))
			local price = if index == count then total - share * (count - 1) else share
			local uid = Rules.hatch(
				config,
				deps.economy,
				deps.inventory,
				player,
				data,
				function()
					return critter.id
				end,
				price,
				function(id)
					return deps.held(player, id)
				end,
				currency
			)
			if not uid then
				break
			end
			data.eventPity, data.inventory[uid].power = pity, power
			table.insert(got, critter.id)
			deps.hatched(player, data, critter.id)
		end
		deps.sync(player, data)
		return got
	end

	return self
end

return CritterEgg
