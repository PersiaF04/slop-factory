--!strict
-- Live ops on the server (#333): the spec's `liveops` block (Config.liveops) plus the live
-- config `lune run tools/liveops` writes. Polls the LiveConfig DataStore entry through
-- RemoteConfig (keeping the last good one), feeds running events' boosts into the `event`
-- multiplier source, and pays the daily streak on a claim intent, once per server day.

local DailyStreak = require("./DailyStreak")
local LiveEvents = require("./LiveEvents")
local RateLimit = require("./RateLimit")
local Remote = require("./Remote")
local RemoteConfig = require("./RemoteConfig")

local LiveOps = {}

LiveOps.STORE, LiveOps.ENTRY, LiveOps.POLL_SECONDS = "LiveConfig", "live", 60

export type Options = {
	config: any, -- Config.liveops: { streak: { currency, rewards, resetHour, reset?, freezes? }?, events }
	saves: any, -- Saves: get(player) -> data?
	economy: any, -- Economy
	multipliers: { [string]: { number } }, -- the Multipliers stack whose `event` source we own
	store: any, -- DataStore (GetAsync)
	analytics: any?, -- Analytics: custom(player, name, value)
	clock: (() -> number)?, -- server unix seconds; default workspace:GetServerTimeNow()
	send: ((player: any, view: { [string]: any }) -> ())?, -- set by start: fires StreakSync
	-- After a paid claim: the save and its new streak day (a game's own day-N gift, #888).
	claimed: ((player: any, data: any, streak: number) -> ())?,
	-- Specs inject both: the Players service (its PlayerRemoving frees a leaving player's
	-- claim bucket; in-game the service is used) and the claim limiter itself.
	players: any?,
	limiter: RateLimit.RateLimit?,
}

-- The fresh-save fields live ops uses: the last claimed streak day (-1 = never) and count.
function LiveOps.defaults(): { [string]: any }
	return { daily = { day = -1, streak = 0 } }
end

function LiveOps.new(options: Options)
	local streak = options.config.streak
	-- A missed day pauses the streak; `reset` restarts it after `freezes` free freezes (DailyStreak).
	local daily = streak
		and {
			currency = streak.currency,
			rewards = streak.rewards,
			resetHourUtc = streak.resetHour,
			reset = streak.reset,
			freezes = streak.freezes,
		}
	local now: () -> number = options.clock
		or function(): number
			return workspace:GetServerTimeNow()
		end
	local remote = RemoteConfig.new({
		defaults = { events = options.config.events or {} },
		fetch = RemoteConfig.fromDataStore(options.store, LiveOps.ENTRY),
		validate = function(values)
			return LiveEvents.validate(values.events)
		end,
	})
	local self = {}

	-- Re-reads the live config (a bad or missing entry keeps the last good one) and sets the
	-- `event` multipliers from the events running now.
	function self.refresh(): (boolean, string?)
		local ok, reason = remote:refresh()
		options.multipliers.event = LiveEvents.boosts(remote:get("events"), now())
		return ok, reason
	end

	-- Pays today's streak reward through Economy; a second claim the same server day pays 0.
	function self.claim(player: any): (boolean, string?)
		local data = options.saves.get(player)
		if not daily or not data then
			return false, if daily then "not loaded" else "no streak"
		end
		local ok, reason = DailyStreak.claim(daily, options.economy, player, data, now())
		if ok and options.analytics then
			options.analytics.custom(player, "DailyStreak", data.daily.streak)
		end
		if ok and options.claimed then
			options.claimed(player, data, data.daily.streak)
		end
		return ok, reason
	end

	-- What the streak panel shows (#334): whether a claim pays now, the day it would pay and
	-- its reward, the reward list, and the events running now with their end times.
	function self.view(player: any): { [string]: any }
		local data = options.saves.get(player)
		local running = {}
		for _, event in LiveEvents.active(remote:get("events"), now()) do
			table.insert(running, { id = event.id, endsAt = event.endsAt })
		end
		local day = if daily and data then DailyStreak.next(daily, data, now()) else 0
		local safe = not (daily and daily.reset and data)
		return {
			ready = day > 0,
			day = if day > 0 then day else (data and data.daily and data.daily.streak or 0),
			reward = if daily and day > 0 then DailyStreak.reward(daily, day) else 0,
			rewards = if daily then daily.rewards else {},
			events = running,
			now = now(),
			-- When the next streak day opens, and the free freezes left when a missed day can
			-- restart the streak (nil: a missed day only pauses it, so the streak is safe).
			nextAt = if daily then DailyStreak.nextAt(daily, now()) else 0,
			freezes = if safe then nil else DailyStreak.freezesLeft(daily, data),
		}
	end

	-- Sends the player their view (start wires it to StreakSync); call when their save loads.
	function self.push(player: any)
		if options.send then
			options.send(player, self.view(player))
		end
	end

	return self
end

-- Starts live ops on a game server: the poll loop, a rate-limited `ClaimStreak` remote (no
-- arguments) and a `StreakSync` view under `remotes`. Returns the LiveOps object; call its
-- push(player) once the player's save loads.
function LiveOps.start(options: Options, remotes: Instance)
	local sync = Instance.new("RemoteEvent")
	sync.Name, sync.Parent = "StreakSync", remotes
	local wired = table.clone(options)
	wired.send = function(player, view)
		sync:FireClient(player, view)
	end
	local live = LiveOps.new(wired)
	local claim = Instance.new("RemoteEvent")
	claim.Name, claim.Parent = "ClaimStreak", remotes
	local limiter = options.limiter or RateLimit.new(2, 0.2)
	claim.OnServerEvent:Connect(Remote.guard({
		checks = {},
		limiter = limiter,
		handler = function(player)
			live.claim(player)
			live.push(player)
		end,
	}))
	Remote.forgetOnLeave(limiter, options.players)
	task.spawn(function()
		while true do
			live.refresh()
			task.wait(LiveOps.POLL_SECONDS)
		end
	end)
	return live
end

return LiveOps
