--!strict
-- Daily login streak. Days come from the server's clock (unix seconds, UTC) with one reset hour
-- per game, never from the client, so changing time zone cannot skip or repeat a day.
-- Claiming on the next day extends the streak. A missed day pauses it: the next claim carries on
-- where it stopped (engagement rule 10: a broken streak cuts re-engagement). Only `reset = true`
-- restarts a missed streak at day 1, and even then `freezes` (default 2) free streak freezes cover
-- missed days first. There is no "streak lost" result. Read untyped so existing Config literals
-- stay compatible (`pause = true` is the default now and changes nothing).

local Economy = require("./Economy")

export type Config = {
	currency: string,
	rewards: { number }, -- rewards[k] for streak day k; past the end the list repeats
	resetHourUtc: number?, -- hour (0-23, UTC) the day turns over; default 0
	-- Read untyped: `reset` (true: a missed day past the freezes restarts at day 1) and
	-- `freezes` (free freezes per save when `reset` is on; default 2).
}

local DailyStreak = {}

local DAY = 86400
DailyStreak.FREEZES = 2

function DailyStreak.dayIndex(config: Config, now: number): number
	return (now - (config.resetHourUtc or 0) * 3600) // DAY
end

-- Server time (unix seconds) the next streak day opens, so a client can count down to it.
function DailyStreak.nextAt(config: Config, now: number): number
	return (DailyStreak.dayIndex(config, now) + 1) * DAY + (config.resetHourUtc or 0) * 3600
end

-- Reward for streak day `streak` (1-based), cycling through the list.
function DailyStreak.reward(config: Config, streak: number): number
	return config.rewards[(streak - 1) % #config.rewards + 1]
end

-- Streak the player would be on if they claimed at `now` (0 if already claimed today).
-- Free freezes a save has left (only spent when `reset` is on).
function DailyStreak.freezesLeft(config: Config, data: any): number
	local used = data.daily and data.daily.frozen or 0
	return math.max(0, ((config :: any).freezes or DailyStreak.FREEZES) - used)
end

-- Days a claim at `now` would spend from the freezes (0 when none are needed).
local function freezesNeeded(config: Config, saved: any, today: number): number
	local missed = today - saved.day - 1
	return if (config :: any).reset and missed > 0 then missed else 0
end

function DailyStreak.next(config: Config, data: any, now: number): number
	local saved = data.daily
	local today = DailyStreak.dayIndex(config, now)
	if saved == nil or saved.day < 0 then
		return 1
	elseif today < saved.day + 1 then
		return 0 -- same day, or the clock went backwards
	elseif freezesNeeded(config, saved, today) > DailyStreak.freezesLeft(config, data) then
		return 1
	end
	return saved.streak + 1
end

-- Server-side handler for a claim intent (the remote takes no arguments).
function DailyStreak.claim(
	config: Config,
	economy: Economy.Economy,
	owner: any,
	data: any,
	now: number
): (boolean, string?)
	local streak = DailyStreak.next(config, data, now)
	if streak == 0 then
		return false, "already claimed today"
	end
	local amount = DailyStreak.reward(config, streak)
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.currency, amount = amount, reason = "DailyStreak" }
	)
	if ok then
		local saved, today = data.daily, DailyStreak.dayIndex(config, now)
		local frozen = saved and saved.frozen or 0
		if streak > 1 then
			frozen += freezesNeeded(config, saved, today)
		end
		data.daily = { day = today, streak = streak, frozen = frozen }
	end
	return ok, reason
end

return DailyStreak
