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
	config: any, -- Config.liveops: { streak: { currency, rewards, resetHour }?, events }
	saves: any, -- Saves: get(player) -> data?
	economy: any, -- Economy
	multipliers: { [string]: { number } }, -- the Multipliers stack whose `event` source we own
	store: any, -- DataStore (GetAsync)
	analytics: any?, -- Analytics: custom(player, name, value)
	clock: (() -> number)?, -- server unix seconds; default workspace:GetServerTimeNow()
}

-- The fresh-save fields live ops uses: the last claimed streak day (-1 = never) and count.
function LiveOps.defaults(): { [string]: any }
	return { daily = { day = -1, streak = 0 } }
end

function LiveOps.new(options: Options)
	local streak = options.config.streak
	local daily = streak
		and { currency = streak.currency, rewards = streak.rewards, resetHourUtc = streak.resetHour }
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
		return ok, reason
	end

	return self
end

-- Starts live ops on a game server: the poll loop and a rate-limited `ClaimStreak` remote
-- (no arguments) under `remotes`. Returns the LiveOps object.
function LiveOps.start(options: Options, remotes: Instance)
	local live = LiveOps.new(options)
	local claim = Instance.new("RemoteEvent")
	claim.Name, claim.Parent = "ClaimStreak", remotes
	claim.OnServerEvent:Connect(Remote.guard({
		checks = {},
		limiter = RateLimit.new(2, 0.2),
		handler = function(player)
			live.claim(player)
		end,
	}))
	task.spawn(function()
		while true do
			live.refresh()
			task.wait(LiveOps.POLL_SECONDS)
		end
	end)
	return live
end

return LiveOps
