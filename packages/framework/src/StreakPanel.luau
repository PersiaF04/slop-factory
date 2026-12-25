--!strict
-- Client panel for the daily streak and live events (#334): a row per streak day, a claim
-- button and the running event with its end time, all drawn from the server's StreakSync
-- view (LiveOps.view). Texts come from STRINGS, so a game can swap or translate them.

local StreakPanel = {}

StreakPanel.STRINGS = {
	open = "Daily",
	title = "Daily streak",
	day = "Day",
	claim = "Claim",
	claimed = "Come back tomorrow",
	endsIn = "ends in",
}
export type Strings = typeof(StreakPanel.STRINGS)

-- "2h 5m", "4m" or "30s" until an event ends.
function StreakPanel.duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return `{s // 3600}h {s % 3600 // 60}m`
	end
	return if s >= 60 then `{s // 60}m` else `{s}s`
end

-- The panel's texts for a StreakSync view: one per streak day, the claim button, the event.
function StreakPanel.lines(
	view: any,
	strings: Strings
): { days: { string }, claim: string, event: string }
	local days = {}
	for k, reward in view.rewards do
		local mark = if view.day > 0 and k == (view.day - 1) % #view.rewards + 1 then "> " else ""
		table.insert(days, `{mark}{strings.day} {k}: {reward}`)
	end
	local event = view.events[1]
	return {
		days = days,
		claim = if view.ready then `{strings.claim} {view.reward}` else strings.claimed,
		event = if event
			then `{event.id} {strings.endsIn} {StreakPanel.duration(event.endsAt - view.now)}`
			else "",
	}
end

return StreakPanel
