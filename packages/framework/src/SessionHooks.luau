--!strict
-- Session hooks (#295 part 20): the join-and-leave UI that makes coming back feel worth it —
-- a streak calendar on join with tomorrow's reward previewed, a "while you were away"
-- earnings line on return, an event banner with a live countdown (events only, never
-- purchases), and a session-end summary of progress and the next milestone's gap. Pure
-- view data a client binds to its screens; nothing here owns the clock or the wallet.

local DailyStreak = require("./DailyStreak")

local SessionHooks = {}

export type Cell = { streak: number, reward: number, state: string } -- claimed | today | next | locked
export type Away = { amount: number, currency: string, seconds: number }
-- `rate`: progress per second at the current pace, for an ETA (engagement rule 4: the next goal
-- is shown with how long it takes, not left for the player to remember).
export type Milestone = { name: string, progress: number, needed: number, rate: number? }

SessionHooks.CALENDAR_DAYS = 7
SessionHooks.AWAY_CAP_SECONDS = 8 * 3600 -- offline earnings stop after one sleep
SessionHooks.MAX_AWAY_CAP_SECONDS = 24 * 3600 -- an upgraded cap never passes one day (rule 11)

-- The offline cap after `extraSeconds` of upgrades, never under 8 h or over 24 h.
function SessionHooks.awayCap(extraSeconds: number?): number
	local cap = SessionHooks.AWAY_CAP_SECONDS + math.max(0, extraSeconds or 0)
	return math.min(cap, SessionHooks.MAX_AWAY_CAP_SECONDS)
end

-- The streak calendar: one cell per reward day, today's claim marked, tomorrow's reward
-- previewed so there is always a reason to come back.
function SessionHooks.calendar(config: DailyStreak.Config, data: any, now: number): { Cell }
	local streak = DailyStreak.next(config, data, now)
	-- A claim is open now ("today", then the day after previews as "next"), or the next
	-- reward opens tomorrow.
	local start = if streak > 0 then streak else (data.daily and data.daily.streak or 0) + 1
	local cells = {}
	for k = 0, SessionHooks.CALENDAR_DAYS - 1 do
		local day = start + k
		local state = "locked"
		if streak > 0 and k == 0 then
			state = "today"
		elseif k == (if streak > 0 then 1 else 0) then
			state = "next"
		end
		table.insert(
			cells,
			{ streak = day, reward = DailyStreak.reward(config, day), state = state }
		)
	end
	return cells
end

-- Offline earnings on return: `rate` per second for `away` seconds, capped so a night
-- away never out-earns playing. Nothing when the break was under a minute.
function SessionHooks.away(currency: string, rate: number, awaySeconds: number, cap: number?): Away?
	local seconds = math.min(awaySeconds, cap or SessionHooks.AWAY_CAP_SECONDS)
	local amount = math.floor(rate * seconds)
	if awaySeconds < 60 or amount <= 0 then
		return nil
	end
	return { amount = amount, currency = currency, seconds = awaySeconds }
end

-- "2h 14m" / "9m 30s" style countdown text for the event banner.
function SessionHooks.countdown(endsAt: number, now: number): string
	local left = math.max(0, endsAt - now)
	local hours, mins, secs = left // 3600, (left % 3600) // 60, left % 60
	if hours >= 24 then
		return `{hours // 24}d {hours % 24}h`
	elseif hours > 0 then
		return `{hours}h {mins}m`
	elseif mins > 0 then
		return `{mins}m {secs}s`
	end
	return `{secs}s`
end

-- The session-end summary lines: what was earned this session, then how close the next
-- milestone is (with an ETA when its rate is known), then the offline cap when `awayCap` is
-- given, so the exit screen says how long progress keeps going. Empty gains say so.
function SessionHooks.summary(
	gains: { [string]: number },
	milestone: Milestone?,
	awayCap: number?
): { string }
	local lines = {}
	for currency, amount in gains do
		if amount ~= 0 then
			table.insert(lines, `{if amount > 0 then "+" else ""}{amount} {currency}`)
		end
	end
	if #lines == 0 then
		lines[1] = "No earnings this session"
	end
	if milestone then
		local gap = math.max(0, milestone.needed - milestone.progress)
		local rate = milestone.rate or 0
		local eta = if gap > 0 and rate > 0
			then ` (about {SessionHooks.countdown(math.ceil(gap / rate), 0)})`
			else ""
		table.insert(
			lines,
			if gap > 0 then `{gap} to {milestone.name}{eta}` else `{milestone.name} reached`
		)
	end
	if awayCap then
		table.insert(lines, `Offline progress keeps going for up to {awayCap // 3600} h`)
	end
	return lines
end

return SessionHooks
