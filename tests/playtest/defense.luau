--!strict
-- Scripted new player for the defense template (#295 playtest bar): starts a middle-difficulty
-- match, spends match cash on upgrades (the big-upgrade wow) and new placements, sends each wave
-- once the last is cleared, and after a match levels its units with the Coins it earned. It
-- plays the real Sim, Rules and Meta (Bot.deps).

local Bot = {}

Bot.TICK = 0.5 -- seconds of match per step

-- The Harness passes the framework (`f`) and template modules (`t`, with Meta and Sim).
function Bot.deps(f: any, t: any): any
	return {
		rules = t.Rules,
		sim = t.Sim,
		meta = t.Meta,
		economy = f.Economy.new(t.Config.currencies),
	}
end

function Bot.new(config: any, deps: any)
	local Rules, Sim, Meta, economy = deps.rules, deps.sim, deps.meta, deps.economy
	local data = Meta.defaults(config)
	local difficulty = config.difficulties[math.ceil(#config.difficulties / 2)].id
	local match: any, started, now = nil, 0, 0
	local self = { data = data }

	local function damage(_owner: any, unit: string): number
		return Meta.damageBonus(config, data, unit)
	end

	-- Match cash still needed for the cheapest upgrade or placement, or nil if none is left.
	local function shortfall(): number?
		local best, used = math.huge, {}
		for _, tower in match.towers do
			used[tower.spot] = true
			local upgrade =
				Rules.byId(config.collection.collectibles, tower.unit).upgrades[tower.level + 1]
			best = math.min(best, if upgrade then upgrade.cost else math.huge)
		end
		for spot in config.map.spots do
			for _, id in (if used[spot] then {} else data.loadout) do
				best = math.min(best, Rules.byId(config.collection.collectibles, id).cost)
			end
		end
		return if best < math.huge then math.max(best - match.cash.bot, 0) else nil
	end

	function self.step(_, at: number): { string }
		now = at
		local events = {}
		if not match then
			match, started = Sim.new(config, difficulty, { "bot" }), at
		end
		for uid in match.towers do
			if Rules.upgrade(config, match, "bot", uid) then
				table.insert(events, "wow")
				table.insert(events, "purchase")
			end
		end
		for spot in config.map.spots do
			if Rules.place(config, match, "bot", data.loadout, data.loadout[1], spot) then
				table.insert(events, "purchase")
			end
		end
		Sim.startWave(config, match)
		local before = match.cash.bot
		Sim.step(config, match, Bot.TICK, damage)
		if match.cash.bot > before then
			table.insert(events, "reward")
		end
		if match.result then
			local coins = Meta.reward(config, match)
			economy:apply(
				"bot",
				data,
				{ currency = config.rewards.currency, amount = coins, reason = "Gameplay" }
			)
			for id in data.units do
				while Meta.levelUp(config, economy, "bot", data, id) do
					table.insert(events, "reward")
				end
			end
			match = nil
		end
		return events
	end

	-- Seconds until the current wave is over at worst (every enemy walks the whole path), the
	-- HUD's short goal in a match ("Clear wave n"), or the next purchase if that comes sooner;
	-- the longer goal is winning the match.
	function self.goals(_): { next: number?, long: string? }
		if not match then
			return { next = 0, long = "Win a match" }
		end
		local length, wave = Rules.pathLength(config.map.path), 0
		for _, enemy in match.enemies do
			wave = math.max(wave, (length - enemy.progress) / enemy.speed)
		end
		for _, spawn in match.queue do
			wave = math.max(wave, spawn.at - match.time + length / spawn.speed)
		end
		local short = shortfall()
		local pace = (match.cash.bot - config.match.cash) / math.max(now - started, 1)
		local buy = if short == 0 then 0 elseif short and pace > 0 then short / pace else math.huge
		return { next = math.min(wave, buy), long = "Win a match" }
	end

	return self
end

return Bot
