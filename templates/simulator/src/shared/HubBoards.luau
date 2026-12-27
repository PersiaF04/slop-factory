--!strict
-- The hub leaderboards' pure rules (#1210): which boards there are, what each counts from a
-- save, which scores have grown since the last write, the tap streak behind Best Combo, and
-- the rows a board or the panel draws (medals for the top three, the viewer's own row). The
-- server owns every score (server/HubLeaderboards); this only decides and shapes.
local HubBoards = {}

-- Board ids name OrderedDataStores; `stat` names the save field each one counts.
HubBoards.BOARDS = table.freeze({
	table.freeze({ id = "topBreeze", stat = "breezeEarned", icon = "Breeze" }),
	table.freeze({ id = "topRebirths", stat = "rebirths", icon = "Rebirth" }),
	table.freeze({ id = "topCombo", stat = "bestCombo", icon = "Combo" }),
})

-- Player-facing strings (a string table, never a literal in a client).
HubBoards.TEXT = table.freeze({
	topBreeze = "Top Breeze",
	topRebirths = "Most Rebirths",
	topCombo = "Best Combo",
	title = "Leaderboards",
	open = "Ranks",
	global = "Global",
	friends = "Friends",
	mine = "%s (You)",
	rank = "#%d",
	unranked = "-", -- the viewer's row off the global page: their global rank is unknown
	empty = "No scores yet. Be the first!",
	loading = "Fetching the winds...",
	resting = "The boards are resting. Back soon!",
	flyer = "Flyer",
	updates = "Updates every minute",
})

HubBoards.TOP = 10 -- rows on a board and a panel page
HubBoards.SAVE_EVERY = 60 -- seconds between score writes for a player whose score grew
HubBoards.FRIENDS = 20 -- friends ranked on the Friends tab (each costs a cached read)
HubBoards.MEDALS = table.freeze({ "gold", "silver", "bronze" }) -- by rank; none below 3rd

export type Entry = { userId: number, score: number, rank: number }
export type Row = { rank: number, name: string, score: string, medal: string?, me: boolean }

local byId: { [string]: any } = {}
for _, board in HubBoards.BOARDS do
	byId[board.id] = board
end

function HubBoards.board(id: any): any -- the board with that id, nil for anything else
	return if type(id) == "string" then byId[id] else nil
end

-- A save's score on every board (whole, never negative).
function HubBoards.scores(data: any): { [string]: number }
	local out = {}
	for _, board in HubBoards.BOARDS do
		local value = data and tonumber(data[board.stat]) or 0
		out[board.id] = math.max(0, math.floor(value))
	end
	return out
end

-- The scores that grew past what was last written (`sent`), in board order. Scores only
-- climb, so a smaller one (a stale cache) is never written over a bigger.
function HubBoards.due(sent: { [string]: number }?, scores: { [string]: number }): { any }
	local out = {}
	for _, board in HubBoards.BOARDS do
		local score, was = scores[board.id] or 0, sent and sent[board.id] or 0
		if score > was then
			table.insert(out, { id = board.id, score = score })
		end
	end
	return out
end

-- Breeze a balance change adds to Top Breeze: a gain of the training currency only. Spending
-- and rebirth resets never take Breeze back off the board.
function HubBoards.earned(delta: any, currency: string): number
	if type(delta) ~= "table" or delta.currency ~= currency then
		return 0
	end
	local amount = tonumber(delta.amount) or 0
	return if amount > 0 and amount < math.huge then math.floor(amount) else 0
end

-- The tap streak after a Train at `now`: one more when the last tap was within `window`
-- seconds, else a fresh streak of 1. `last` is the previous { count, at } (nil at first).
function HubBoards.streak(last: any, now: number, window: number): { count: number, at: number }
	local count = if last and now - last.at <= window then last.count + 1 else 1
	return { count = count, at = now }
end

-- A rank as the board prints it; 0 (unknown) reads as a dash.
function HubBoards.rankText(rank: number): string
	return if rank > 0 then string.format(HubBoards.TEXT.rank, rank) else HubBoards.TEXT.unranked
end

-- The rows to draw: the page's entries (at most TOP), then the viewer's own row (`mine`)
-- when it did not make the page; on the global page that row's rank is unknown, so it reads
-- 0 unless `keepRank` (the Friends tab ranks the viewer among them). `names` maps a userId string to a name; a missing one reads Flyer.
function HubBoards.rows(
	entries: { Entry }?,
	names: { [string]: string }?, -- keyed by tostring(userId): a remote keeps string keys
	mine: Entry?,
	abbreviate: (number) -> string,
	keepRank: boolean?
): { Row }
	local out, onPage = {}, false
	local function row(entry: Entry, me: boolean): Row
		local name = names and names[tostring(entry.userId)] or HubBoards.TEXT.flyer
		return {
			rank = entry.rank,
			name = if me then string.format(HubBoards.TEXT.mine, name) else name,
			score = abbreviate(entry.score),
			medal = HubBoards.MEDALS[entry.rank],
			me = me,
		}
	end
	local page: { Entry } = entries or {}
	for i, entry in page do
		if i > HubBoards.TOP then
			break
		end
		local me = mine ~= nil and entry.userId == mine.userId
		onPage = onPage or me
		table.insert(out, row(entry, me))
	end
	if mine and not onPage and mine.score > 0 then
		local own = row(mine, true)
		own.rank = if keepRank then mine.rank else 0
		own.medal = if keepRank then own.medal else nil
		table.insert(out, own)
	end
	return out
end

return HubBoards
