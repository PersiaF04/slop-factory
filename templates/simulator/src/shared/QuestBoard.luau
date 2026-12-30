--!strict
-- The hub quest notice board (#1180, part of #1175): the pure view model behind its pinned
-- paper notes. The server owns every slate and every claim; this only reads what QuestSync and
-- EventQuestSync pushed. Notes keep their slate order, so a claim stamp lands on the note the
-- player tapped, never on one that shuffled under it.
local QuestBoard = {}

export type Row = {
	id: string,
	kind: string,
	goal: number,
	got: number,
	claimed: boolean?,
	reward: any,
	text: string?,
}
export type State = "open" | "ready" | "pending" | "claimed"
export type Note = Row & { state: State, fraction: number, icon: string }

-- The drawn reward glyphs: a gold coin, a cut-gem diamond and a boost arrow.
QuestBoard.ICONS = table.freeze({ "coin", "gem", "boost" })
QuestBoard.GEMS = table.freeze({ Gems = true, Shards = true }) -- drawn as a cut gem
QuestBoard.PENDING = 3 -- seconds a tapped Claim waits for the server before it reopens

function QuestBoard.icon(reward: any): string
	if type(reward) == "table" and reward.currency then
		return if QuestBoard.GEMS[reward.currency] then "gem" else "coin"
	end
	return if type(reward) == "table" and reward.boost then "boost" else "coin"
end

-- A daily or weekly slate ({picks, progress, claimed}) as rows; EventQuestSync already sends
-- rows of this shape ({id, kind, text, goal, got, claimed, reward}).
function QuestBoard.rows(slate: any): { Row }
	local out = {}
	if type(slate) == "table" and type(slate.picks) == "table" then
		for _, pick in slate.picks do
			table.insert(out, {
				id = pick.id,
				kind = pick.kind,
				goal = pick.goal,
				got = (slate.progress or {})[pick.id] or 0,
				claimed = (slate.claimed or {})[pick.id] == true,
				reward = pick.reward,
			})
		end
	end
	return out
end

-- What each note shows; `pending` holds ids tapped and not yet confirmed by the server.
function QuestBoard.notes(rows: any, pending: { [string]: boolean }?): { Note }
	local out = {}
	for _, row in (if type(rows) == "table" then rows else {}) :: { any } do
		local goal = math.max(tonumber(row.goal) or 1, 1)
		local got = tonumber(row.got) or 0
		got = math.clamp(math.floor(if got == got then got else 0), 0, goal)
		local state: State = if row.claimed
			then "claimed"
			elseif got < goal then "open"
			elseif pending and pending[row.id] then "pending"
			else "ready"
		if row.claimed then
			got = goal
		end
		local n: any = table.clone(row) -- a Row grown into a Note
		n.goal, n.got, n.state, n.fraction = goal, got, state, got / goal
		n.icon = QuestBoard.icon(row.reward)
		table.insert(out, n)
	end
	return out
end

-- The board's phone-first section order (#1756): what a tap can claim first, then the picks
-- still in progress, the claimed slips last. Slate order is kept inside each section, so a
-- stamp still lands on the note the player tapped, never on one that shuffled under it.
QuestBoard.SECTIONS = table.freeze({ "ready", "active", "done" })

-- Notes grouped into the board's sections by the real claimability rule (state): open and
-- pending wait under "active", claimed under "done"; empty sections are omitted.
function QuestBoard.sections(notes: { Note }): { { id: string, notes: { Note } } }
	local g: { [string]: { Note } } = { ready = {}, active = {}, done = {} }
	for _, n in notes do
		local s = if n.state == "ready"
			then "ready"
			elseif n.state == "claimed" then "done"
			else "active"
		table.insert(g[s], n)
	end
	local out = {}
	for _, id in QuestBoard.SECTIONS do
		if #g[id] > 0 then
			table.insert(out, { id = id, notes = g[id] })
		end
	end
	return out
end

-- How many notes a tap can claim now (the present button's badge).
function QuestBoard.claimable(notes: { Note }): number
	local count = 0
	for _, n in notes do
		count += if n.state == "ready" then 1 else 0 -- pending waits on the server, not a tap
	end
	return count
end

-- Ids the server newly confirmed as claimed between two renders: the notes that get a stamp.
function QuestBoard.stamped(before: { Note }, after: { Note }): { string }
	local was = {}
	for _, n in before do
		was[n.id] = n.state
	end
	local out = {}
	for _, n in after do
		if n.state == "claimed" and was[n.id] ~= nil and was[n.id] ~= "claimed" then
			table.insert(out, n.id)
		end
	end
	return out
end

-- The refresh timer: "2d 04h" past a day, "4h 12m" past an hour, else "12:05".
function QuestBoard.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 86400 then
		return string.format("%dd %02dh", s // 86400, s % 86400 // 3600)
	elseif s >= 3600 then
		return string.format("%dh %02dm", s // 3600, s % 3600 // 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

-- The span a just-claimed pick was in and how many of that slate are claimed now (1 = the
-- first of the period), for the server's DailyQuestClaimed / WeeklyQuestClaimed funnel.
function QuestBoard.claimedIn(quests: any, id: string): (string?, number)
	for _, span in { "daily", "weekly" } do
		local slate = type(quests) == "table" and quests[span]
		if type(slate) == "table" and type(slate.claimed) == "table" and slate.claimed[id] then
			local count = 0
			for _ in slate.claimed do
				count += 1
			end
			return span, count
		end
	end
	return nil, 0
end

return table.freeze(QuestBoard)
