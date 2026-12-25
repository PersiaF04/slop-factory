--!strict
-- Scheduled events from remote config: each runs over [startsAt, endsAt) in unix seconds (UTC)
-- on the server's clock, may add a boost to the "event" multiplier source, and may sell limited
-- items that can only be bought while it runs.

export type Event = {
	id: string,
	startsAt: number,
	endsAt: number,
	boost: number?, -- added to the "event" source of a Multipliers stack
	items: { string }?, -- limited items on sale only during the event
}

local LiveEvents = {}

local DAY = 86400

-- Errors for a schedule, naming the event; empty when it is valid.
function LiveEvents.validate(events: { Event }): { string }
	local errors, seen = {}, {}
	for i, event in events do
		local name = `events[{i}] ({event.id})`
		if type(event.id) ~= "string" or seen[event.id] then
			table.insert(errors, `{name}: id must be a unique string`)
		end
		if type(event.id) == "string" then
			seen[event.id] = true
		end
		if
			type(event.startsAt) ~= "number"
			or type(event.endsAt) ~= "number"
			or event.endsAt <= event.startsAt
		then
			table.insert(errors, `{name}: endsAt must be after startsAt`)
		end
		if
			event.boost ~= nil
			and not (type(event.boost) == "number" and event.boost >= 0 and event.boost < 100)
		then
			table.insert(errors, `{name}: boost must be a number from 0 to 100`)
		end
	end
	return errors
end

function LiveEvents.active(events: { Event }, now: number): { Event }
	local running = {}
	for _, event in events do
		if event.startsAt <= now and now < event.endsAt then
			table.insert(running, event)
		end
	end
	return running
end

-- Bonuses for the "event" source of a Multipliers stack at `now`.
function LiveEvents.boosts(events: { Event }, now: number): { number }
	local bonuses = {}
	for _, event in LiveEvents.active(events, now) do
		table.insert(bonuses, event.boost or 0)
	end
	return bonuses
end

-- Whether a limited item is on sale at `now`. Items no event lists are not limited.
function LiveEvents.onSale(events: { Event }, item: string, now: number): boolean
	local limited = false
	for _, event in events do
		if event.items and table.find(event.items, item) then
			limited = true
			if event.startsAt <= now and now < event.endsAt then
				return true
			end
		end
	end
	return not limited
end

-- Weekend multiplier preset: Saturday 00:00 to Monday 00:00 UTC for `weeks` weekends from `from`.
function LiveEvents.weekends(from: number, weeks: number, boost: number): { Event }
	-- Day 0 of unix time (1970-01-01) was a Thursday, so Saturday is day 2 mod 7.
	local day = from // DAY
	local saturday = day + (2 - day) % 7
	local events = {}
	for w = 0, weeks - 1 do
		local start = (saturday + 7 * w) * DAY
		table.insert(events, {
			id = `weekend-{start // DAY}`,
			startsAt = start,
			endsAt = start + 2 * DAY,
			boost = boost,
		})
	end
	return events
end

return LiveEvents
