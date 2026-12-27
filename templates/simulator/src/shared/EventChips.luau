--!strict
-- Event chips (#1188, part of the #1175 UI upgrade): Breeze Rush, Gust Hour and the paid
-- 2x Breeze / 2x Luck boosts as one consistent chip each — a paper-cut icon, a label and a
-- ticking timer — stacked under the notice line (Slots.chips). Pure and require-free: the
-- client passes Rules.rush / Rules.gust (the shared server clock) and the server's Boost*
-- attributes (seconds left), so a chip only ever shows what the server decided.
--
--   local chips = EventChips.list({ rush = { Rules.rush(Config, now) },
--   	gust = { Rules.gust(now) }, boosts = { breeze = 840, luck = 0 } }, Slots.chips.count)

local EventChips = {}

-- Player-facing strings, one table so they can be translated (#156). Labels stay within
-- EventChips.LABEL characters so the slot's measured line holds them on a 390 px phone.
EventChips.TEXT = table.freeze({
	rush = "Rush",
	gust = "Gust Hour",
	breeze = "Breeze x2",
	luck = "Luck x2",
	soon = "in %s", -- an upcoming event counts down to its start
})
EventChips.LABEL = 9
EventChips.URGENT = 30 -- seconds left when a running chip starts to pulse
EventChips.SOON = 300 -- an event shows its "in 4:59" chip only this close to its start
EventChips.ORDER = table.freeze({ "rush", "gust", "breeze", "luck" })

-- "4:59" under an hour, "1:02:03" past it; never negative.
function EventChips.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

export type Chip = {
	id: string, -- an EventChips.ORDER name: the art, tone and label key
	label: string,
	timer: string,
	left: number,
	live: boolean, -- running (false: an event counting down to its start)
	urgent: boolean, -- running with EventChips.URGENT seconds or fewer left
}
export type State = {
	rush: { any }?, -- { on, left } from Rules.rush; nil when the game runs no Rush
	gust: { any }?, -- { on, left } from Rules.gust
	boosts: { [string]: number }?, -- seconds left per boost (the Boost* attributes)
}

local function chip(id: string, live: boolean, left: number): Chip
	local timer = EventChips.clock(left)
	return {
		id = id,
		label = (EventChips.TEXT :: any)[id],
		timer = if live then timer else string.format(EventChips.TEXT.soon, timer),
		left = math.max(0, math.floor(left)),
		live = live,
		urgent = live and left <= EventChips.URGENT,
	}
end

-- The chips to show, at most `count`: running ones first (soonest to end first), then events
-- starting within EventChips.SOON; ties keep EventChips.ORDER, so the stack never shuffles.
function EventChips.list(state: State, count: number?): { Chip }
	local out = {}
	for _, id in { "rush", "gust" } do
		local event = (state :: any)[id]
		if event and (event[1] == true or (event[2] or 0) <= EventChips.SOON) then
			table.insert(out, chip(id, event[1] == true, event[2] or 0))
		end
	end
	for _, id in { "breeze", "luck" } do
		local left = state.boosts and state.boosts[id] or 0
		if left > 0 then
			table.insert(out, chip(id, true, left))
		end
	end
	local rank = {}
	for i, id in EventChips.ORDER do
		rank[id] = i
	end
	table.sort(out, function(a, b)
		if a.live ~= b.live then
			return a.live
		elseif a.left ~= b.left then
			return a.left < b.left
		end
		return rank[a.id] < rank[b.id]
	end)
	for i = #out, (count or #out) + 1, -1 do
		out[i] = nil
	end
	return out
end

return table.freeze(EventChips)
