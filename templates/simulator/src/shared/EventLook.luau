--!strict
-- EventLook (#1145, change 14 of #1131): a weekend event's look, pure. While the spec's event
-- runs, the HUD takes Theme.event's derived tokens (the event hue as the accent, kraft tinted
-- toward it) and a ribbon names it with an honest countdown: the real seconds to the spec's
-- `ends` (or `starts`, in the week before), always rounded down, never invented. An event
-- that has no end left to count (a dev place running it past its window) shows no clock.
-- Require-free apart from Theme, so Lune specs load it as is.
--
--   local look = EventLook.state(Config, workspace:GetServerTimeNow(), game.PlaceId, Rules)
--   if look.phase == "on" then ribbon.Text = EventLook.ribbon(look, Rules.TEMPEST_TEXT.short) end
local Theme = require("./Theme")

local EventLook = {}

-- Player-facing strings (the HardcodedUi gate, #156): one table so it can be translated.
EventLook.TEXT = table.freeze({
	on = "%s is on!", -- the ribbon's title while it runs
	soon = "%s is coming", -- in the week before
	ends = "Ends in %s",
	starts = "Starts in %s",
	days = "%dd %02dh", -- 2d 04h: a day or more away
	hours = "%dh %02dm", -- 5h 07m
	minutes = "%dm %02ds", -- 12m 09s: the last hour counts seconds
})
EventLook.HUE = "#2bb3e8" -- the default event hue (storm-lit sky); a spec `colour` overrides it
EventLook.SOON = 7 * 86400 -- seconds before `starts` the ribbon begins to count down

export type Phase = "on" | "soon" | "off"
export type Look = {
	phase: Phase,
	left: number, -- whole seconds to the next change (end when on, start when soon); 0 if none
	tokens: Theme.Tokens, -- what the HUD should wear now: the event's tokens, or the base
}

-- `seconds` as the shortest honest clock: floored, never rounding a deadline closer or later.
function EventLook.clock(seconds: number): string
	local s, T = math.max(0, math.floor(seconds)), EventLook.TEXT
	if s >= 86400 then
		return string.format(T.days, s // 86400, (s % 86400) // 3600)
	elseif s >= 3600 then
		return string.format(T.hours, s // 3600, (s % 3600) // 60)
	end
	return string.format(T.minutes, s // 60, s % 60)
end

-- The event's derived tokens (its own `colour` when the spec gives one).
function EventLook.tokens(config: any): Theme.Tokens
	local event = config.event or {}
	return Theme.event(Theme.base, event.colour or EventLook.HUE)
end

-- The look at server time `now` on `placeId`; `rules` is shared/Rules (its event() decides
-- whether it runs, so the HUD and the server's window always agree).
function EventLook.state(config: any, now: number, placeId: number?, rules: any): Look
	local event = config.event
	if not event then
		return { phase = "off", left = 0, tokens = Theme.base }
	end
	local on, left = rules.event(config, now, placeId)
	if on then
		return { phase = "on", left = math.floor(left), tokens = EventLook.tokens(config) }
	end
	local wait = math.floor(event.starts - now)
	local soon = wait > 0 and wait <= EventLook.SOON
	return {
		phase = if soon then "soon" else "off",
		left = if soon then wait else 0,
		tokens = Theme.base,
	}
end

-- The ribbon's two lines for a look: the title, and the countdown (nil when there is none).
function EventLook.ribbon(look: Look, name: string): (string, string?)
	local T = EventLook.TEXT
	local title = string.format(if look.phase == "on" then T.on else T.soon, name)
	if look.left <= 0 then
		return title, nil
	end
	return title,
		string.format(if look.phase == "on" then T.ends else T.starts, EventLook.clock(look.left))
end

return table.freeze(EventLook)
