--!strict
-- Rpg return hooks on the server's clock (unix seconds, UTC), beside rested XP (Rules.rest):
-- * a daily streak that pays a share of a level in XP, escalating to a whole level on day 7
--   (DailyStreak's day rules, so time zones can't skip a day; a missed day restarts, nothing
--   is ever taken away),
-- * Emberfall, a timed event for the first EVENT_SECONDS of every UTC hour where kills pay
--   EVENT_XP times the XP.

local Rules = require("./Rules")

local Hooks = {}

-- HUD strings (string table, never literals in the client).
Hooks.TEXT = {
	daily = "Daily XP",
	claimed = "Day %d streak: +%d XP",
	tomorrow = "Come back tomorrow: day %d pays %d%% of a level",
	event = "Emberfall! Kills pay x%.1f XP for %d:%02d",
	nextEvent = "Next Emberfall in %d min",
}

-- Rewards are percent of the current level's XP to next, so they stay worth it at any level.
Hooks.DAILY = { currency = "xp", rewards = { 25, 25, 50, 25, 25, 50, 100 }, resetHourUtc = 0 }

-- Config.liveops -> LiveOps.start options: the streak pays percent-of-level XP on a
-- ClaimStreak tap; events come from the LiveConfig entry.
function Hooks.liveops(liveops: any?): any
	local events = if liveops then liveops.events else nil
	return {
		streak = { currency = "xp", rewards = Hooks.DAILY.rewards, resetHour = 0 },
		events = events or {},
	}
end
Hooks.EVENT_SECONDS = 600
Hooks.EVENT_XP = 1.5

-- What DailyStreak.claim(Hooks.DAILY, wallet, player, data, now) pays into: XP for the
-- percent, applied with Rules.addXp; wallet.paid is the XP of the last claim (0 if none).
function Hooks.wallet(config: any): any
	local wallet = { paid = 0 }
	function wallet.apply(_self: any, _owner: any, data: any, grant: any): (boolean, string?)
		wallet.paid = math.floor(grant.amount / 100 * Rules.xpToNext(config, data.level))
		Rules.addXp(config, data, wallet.paid)
		return true, nil
	end
	return wallet
end

-- The reward for streak day `streak` (1-based), cycling like DailyStreak.reward.
function Hooks.reward(streak: number): number
	local rewards = Hooks.DAILY.rewards
	return rewards[(streak - 1) % #rewards + 1]
end

-- Whether Emberfall runs at `now`, and seconds until its next change (start or end).
function Hooks.event(now: number): (boolean, number)
	local into = now % 3600
	if into < Hooks.EVENT_SECONDS then
		return true, Hooks.EVENT_SECONDS - into
	end
	return false, 3600 - into
end

-- Kill XP at `now`: boosted while Emberfall runs.
function Hooks.killXp(xp: number, now: number): number
	return if Hooks.event(now) then math.floor(xp * Hooks.EVENT_XP) else xp
end

-- The event banner at `now`.
function Hooks.eventText(now: number): string
	local running, left = Hooks.event(math.floor(now))
	if running then
		return string.format(Hooks.TEXT.event, Hooks.EVENT_XP, left // 60, left % 60)
	end
	return string.format(Hooks.TEXT.nextEvent, math.ceil(left / 60))
end

-- The daily result line: XP paid, or (already claimed) tomorrow's reward as a preview.
function Hooks.dailyText(paid: number, streak: number): string
	if paid > 0 then
		return string.format(Hooks.TEXT.claimed, streak, paid)
	end
	return string.format(Hooks.TEXT.tomorrow, streak + 1, Hooks.reward(streak + 1))
end

return Hooks
