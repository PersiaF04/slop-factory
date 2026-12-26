--!strict
-- The Tempest questline (#981): the five `event.quests` steps the spec lists, tracked on
-- the save's `eventQuests` slate ({ progress, claimed }, nil on older saves — it lazy-inits,
-- no migration). The server feeds `progress` from its confirmed hooks (the raid's progress
-- calls, every Static economy apply for earnEvent) and pays each reward once through `claim`.
-- Pure rules — the server applies what `claim` returns; the card renders `state`.

local EventQuests = {}

local function slate(data: any): any
	data.eventQuests = data.eventQuests or { progress = {}, claimed = {} }
	return data.eventQuests
end

local function quests(config: any): { any }
	return (config.event and config.event.quests) or {}
end

-- Server-confirmed `amount` of `kind` moves every open step of that kind, capped at target.
-- Returns how many steps moved, so the caller only dirties sync on real change.
function EventQuests.progress(config: any, data: any, kind: string, amount: number): number
	local held = slate(data)
	local moved = 0
	for _, q in quests(config) do
		if q.kind == kind and not held.claimed[q.id] and (held.progress[q.id] or 0) < q.target then
			local before = held.progress[q.id] or 0
			held.progress[q.id] = math.min(q.target, before + amount)
			moved += 1
		end
	end
	return moved
end

-- The card's view: every step in spec order with got/done/claimed and its reward table.
function EventQuests.state(config: any, data: any): { any }
	local held = slate(data)
	local rows = {}
	for _, q in quests(config) do
		local got = held.progress[q.id] or 0
		table.insert(rows, {
			id = q.id,
			kind = q.kind,
			text = q.text,
			goal = q.target,
			got = got,
			done = got >= q.target,
			claimed = held.claimed[q.id] == true,
			reward = q.reward,
		})
	end
	return rows
end

-- Claim a finished step: its reward the first time, nil after that or before it is done.
function EventQuests.claim(config: any, data: any, id: string): any?
	local held = slate(data)
	for _, q in quests(config) do
		if q.id == id then
			if (held.progress[id] or 0) >= q.target and not held.claimed[id] then
				held.claimed[id] = true
				return q.reward
			end
			return nil
		end
	end
	return nil
end

return EventQuests
