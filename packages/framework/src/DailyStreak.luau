--!strict
-- Daily login streak. Days come from the server's clock (unix seconds, UTC) with one reset hour
-- per game, never from the client, so changing time zone cannot skip or repeat a day.
-- Claiming on the next day extends the streak; missing a day starts again at day 1, or with
-- `pause = true` in the config (docs/research: a broken streak cuts re-engagement) carries on
-- where it stopped. Read untyped so existing Config literals stay compatible.

local Economy = require("./Economy")

export type Config = {
	currency: string,
	rewards: { number }, -- rewards[k] for streak day k; past the end the list repeats
	resetHourUtc: number?, -- hour (0-23, UTC) the day turns over; default 0
}

local DailyStreak = {}

local DAY = 86400

function DailyStreak.dayIndex(config: Config, now: number): number
	return (now - (config.resetHourUtc or 0) * 3600) // DAY
end

-- Reward for streak day `streak` (1-based), cycling through the list.
function DailyStreak.reward(config: Config, streak: number): number
	return config.rewards[(streak - 1) % #config.rewards + 1]
end

-- Streak the player would be on if they claimed at `now` (0 if already claimed today).
function DailyStreak.next(config: Config, data: any, now: number): number
	local saved = data.daily
	local today = DailyStreak.dayIndex(config, now)
	if saved == nil or (today > saved.day + 1 and not (config :: any).pause) then
		return 1
	elseif today >= saved.day + 1 then
		return saved.streak + 1
	end
	return 0 -- same day, or the clock went backwards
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
		data.daily = { day = DailyStreak.dayIndex(config, now), streak = streak }
	end
	return ok, reason
end

return DailyStreak
