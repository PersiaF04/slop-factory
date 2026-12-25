--!strict
-- Scripted new player for the rng playtest (#295 part 13): one roll per roll.seconds through the
-- real Rules.roll (pity included) at base luck, with the harness's deterministic draw. A roll is a
-- reward when it finds a new wisp, a wow when Rules.rollFeel calls it one (the pity tier and
-- rarer), and a near-miss dud is the funny fail. The HUD's short goal and its seconds come from Rules.goals, as the client shows them.
local Bot = {}
Bot.TICK = 1

function Bot.deps(f: any, t: any): any
	local seed = 295 -- the harness's LCG: the same in Lune and the engine place
	return {
		rules = t.Rules,
		pools = {
			all = f.Collectibles.new(t.Config.collection),
			pity = f.Collectibles.new(t.Rules.pitySpec(t.Config)),
		},
		draw = function(pool)
			return f.Odds.roll(pool, 1, function()
				seed = (seed * 1103515245 + 12345) % 2147483648
				return seed / 2147483648
			end)
		end,
	}
end

function Bot.new(config: any, deps: any)
	local Rules = deps.rules
	local data = Rules.defaults()
	local wait = 0
	local self = { data = data }

	function self.step(_, _now: number): { string }
		wait += Bot.TICK
		if wait < config.roll.seconds then
			return {}
		end
		wait = 0
		local item = Rules.roll(config, deps.pools, data, deps.draw)
		local dry = data.dry -- the pity meter after the roll, as the client reads it
		local fresh = data.index[item.id] == 1
		local events = {}
		if fresh then
			table.insert(events, "reward")
		end
		if Rules.better(config, deps.pools.all, data, item) and Rules.equip(data, item.id) then
			table.insert(events, "purchase") -- wearing a better wisp: the rng's upgrade
		end
		local feel = Rules.rollFeel(config, item.rarity, fresh, dry)
		if feel == "wow" then
			table.insert(events, "wow")
		elseif feel == "fail" then
			table.insert(events, "funny") -- a near-miss dud: the comedy block's funny fail
		end
		return events
	end

	function self.goals(_): { next: number?, long: string? }
		local _, long, seconds = Rules.goals(config, data.index, data.dry)
		return { next = seconds - wait, long = long }
	end

	return self
end

return Bot
