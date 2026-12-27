--!strict
-- The daily streak as a week of paper tickets (#1183): which tickets are stamped, which one
-- claims today, the day-7 big prize, the streak-protected flame and the countdown to the next
-- claim, all read from the server's StreakSync view (LiveOps.view). Pure: client/ui/StreakCalendar
-- draws it; the server alone decides a claim and pays it (ClaimStreak takes no arguments).
local StreakCalendar = {}

-- Player-facing text, one table a game can swap or translate (LocalizationService picks up
-- the rendered strings).
StreakCalendar.STRINGS = table.freeze({
	title = "Daily streak",
	day = "Day",
	claimed = "Claimed",
	tapToClaim = "Tap to claim",
	bigPrize = "Big prize",
	nextIn = "Next ticket in",
	ready = "Your ticket is ready",
	protected = "Streak protected",
	freezes = "Freezes left",
})

export type State = "claimed" | "today" | "next" | "locked"
export type Ticket = { day: number, reward: number, state: State, big: boolean }

-- One ticket per streak day of the current week (the reward list's length, 7 in Kite Rush).
-- A ready view claims day `view.day` today; otherwise `view.day` is the streak already claimed.
function StreakCalendar.tickets(view: any): { Ticket }
	local rewards, out = view.rewards or {}, {}
	local n = #rewards
	if n == 0 then
		return out
	end
	local streak = math.max(0, view.day or 0)
	local current = if view.ready then streak else streak + 1 -- the next day a claim pays
	local start = (math.max(current, 1) - 1) // n * n -- streak days before this week
	if not view.ready and streak > 0 and streak % n == 0 then
		start = streak - n -- the week just finished: keep every stamp on show until it rolls
	end
	for k = 1, n do
		local day = start + k
		local state: State = if day < current or (not view.ready and day <= streak)
			then "claimed"
			elseif day == current and view.ready then "today"
			elseif day == current and streak > 0 then "next"
			else "locked"
		table.insert(out, { day = day, reward = rewards[k], state = state, big = k == n })
	end
	return out
end

-- The flame: a missed day only pauses the streak (freezes nil), or free freezes still cover one.
function StreakCalendar.protected(view: any): boolean
	return view.freezes == nil or view.freezes > 0
end

-- Seconds to the next claim, never negative; 0 when a claim is waiting.
function StreakCalendar.remaining(view: any, now: number): number
	if view.ready or not view.nextAt or view.nextAt <= 0 then
		return 0
	end
	return math.max(0, math.ceil(view.nextAt - now))
end

-- "07:04:09" for a countdown, hours first (a streak day is at most 24 h away).
function StreakCalendar.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60)
end

-- The view once its countdown has run out on the client: the next day shows ready to claim.
-- Display only, until the server's next StreakSync; a tap still asks the server, which decides.
function StreakCalendar.rolled(view: any, now: number): any
	if view.ready or not view.nextAt or view.nextAt <= 0 or now < view.nextAt then
		return view
	end
	local rolled = table.clone(view)
	local n = #(view.rewards or {})
	rolled.ready, rolled.day = true, (view.day or 0) + 1
	rolled.reward = if n > 0 then view.rewards[(rolled.day - 1) % n + 1] else 0
	return rolled
end

return StreakCalendar
