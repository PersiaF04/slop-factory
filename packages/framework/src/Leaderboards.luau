--!strict
-- OrderedDataStore leaderboards with cached reads. Scores are written by the server only.
-- Global pages and friends' scores are cached for `ttl` seconds so many players opening a
-- board cost one DataStore read; a failed read serves the last cached result. `top` reads
-- at most `maxPages` deep, since a client may ask for any page number.

export type Entry = { userId: number, score: number, rank: number }
type Cache = { at: number, pages: { { Entry } }, cursor: any }
export type Options = {
	pageSize: number,
	maxPages: number,
	ttl: number,
	friendsTtl: number?, -- seconds a friend's score stays cached (default ttl): one read each
	now: () -> number,
}
export type ServeOptions = {
	limiter: any?, -- RateLimit for the request remote (default 4 burst, 0.5/s)
	friendsOf: ((player: any) -> { number })?, -- caller's friends' userIds, for their rank
	maxPages: number?, -- page values the remote accepts (default 10)
	-- userId strings to names for the reply's rows (may yield; a remote keeps string keys)
	names: ((userIds: { number }) -> { [string]: string })?,
	onRequest: ((player: any, boardId: string) -> ())?, -- e.g. analytics, per served request
	-- Specs inject the Players service; in-game its PlayerRemoving frees a leaving
	-- player's request bucket so the limiter table stays bounded.
	players: any?,
}

local RateLimit = require("./RateLimit")
local Remote = require("./Remote")
local Validate = require("./Validate")

local Leaderboards = {}

local function toEntries(page: { any }, firstRank: number): { Entry }
	local entries = {}
	for i, item in page do
		local userId = tonumber(item.key) :: number
		table.insert(entries, { userId = userId, score = item.value, rank = firstRank + i - 1 })
	end
	return entries
end

-- `store` is an OrderedDataStore (or a fake with the same methods).
function Leaderboards.new(store: any, options: Options)
	local global: Cache? = nil
	local scores: { [number]: { at: number, score: number } } = {}
	local self = {}

	-- Server-side: records a player's score (whole, non-negative).
	function self.submit(userId: number, score: number): boolean
		return (pcall(store.SetAsync, store, tostring(userId), math.max(0, math.floor(score))))
	end

	-- Server-side: records a score only when it beats the stored one (UpdateAsync, so two
	-- servers never lower each other's write). Scores that only climb use this.
	function self.raise(userId: number, score: number): boolean
		local value = math.max(0, math.floor(score))
		return (
			pcall(store.UpdateAsync, store, tostring(userId), function(old: number?)
				return if (old or 0) < value then value else nil -- nil keeps the stored score
			end)
		)
	end

	-- Page `n` (1-based, highest scores first) of the global board.
	function self.top(n: number): { Entry }
		if n < 1 or n > options.maxPages then
			return {}
		end
		local cache = global
		if not cache or options.now() - cache.at >= options.ttl then
			local ok, cursor = pcall(store.GetSortedAsync, store, false, options.pageSize)
			if ok then
				cache = {
					at = options.now(),
					pages = { toEntries(cursor:GetCurrentPage(), 1) },
					cursor = cursor,
				}
				global = cache
			end
		end
		if not cache then
			return {}
		end
		local board = cache :: Cache
		while #board.pages < n and not board.cursor.IsFinished do
			if not pcall(board.cursor.AdvanceToNextPageAsync, board.cursor) then
				break
			end
			local firstRank = #board.pages * options.pageSize + 1
			table.insert(board.pages, toEntries(board.cursor:GetCurrentPage(), firstRank))
		end
		return board.pages[n] or {}
	end

	-- The given players (e.g. the viewer and their friends), ranked among themselves.
	function self.friends(userIds: { number }): { Entry }
		local entries = {}
		for _, userId in userIds do
			local cached = scores[userId]
			if not cached or options.now() - cached.at >= (options.friendsTtl or options.ttl) then
				local ok, score = pcall(store.GetAsync, store, tostring(userId))
				if ok then
					local fresh = { at = options.now(), score = score or 0 }
					scores[userId] = fresh
					cached = fresh
				end
			end
			if cached then
				table.insert(entries, { userId = userId, score = cached.score, rank = 0 })
			end
		end
		table.sort(entries, function(a, b)
			return a.score > b.score or (a.score == b.score and a.userId < b.userId)
		end)
		for i, entry in entries do
			entry.rank = i
		end
		return entries
	end

	return self
end

-- Server-side: wires `remotes.LeaderboardRequest` so clients can pull one page of a board.
-- The reply on `remotes.LeaderboardSync` carries the requested page, the caller's score
-- row (`mine`, ranked among their friends when `friendsOf` is set) and the friends list.
-- The remote is guarded: rate limited and the board id + page validated (#323).
function Leaderboards.serve(remotes: any, boards: { [string]: any }, options: ServeOptions?)
	local opts: ServeOptions = options or {}
	local maxPages: number = opts.maxPages or 10
	local friendsOf = opts.friendsOf
	local limiter = opts.limiter or RateLimit.new(4, 0.5)
	remotes.LeaderboardRequest.OnServerEvent:Connect(Remote.guard({
		limiter = limiter,
		checks = { Validate.string(40), Validate.integer(1, maxPages) },
		handler = function(player: any, boardId: string, page: number)
			local board = boards[boardId]
			if not board then
				return
			end
			local ids: { number } = { player.UserId }
			if friendsOf then
				for _, id in friendsOf(player) do
					table.insert(ids, id)
				end
			end
			local group = board.friends(ids)
			local mine: Entry? = nil
			for _, entry in group do
				if entry.userId == player.UserId then
					mine = entry
					break
				end
			end
			local entries = board.top(page)
			local names = nil
			if opts.names then
				local wanted = table.clone(ids)
				for _, entry in entries do
					table.insert(wanted, entry.userId)
				end
				names = opts.names(wanted)
			end
			if opts.onRequest then
				opts.onRequest(player, boardId)
			end
			remotes.LeaderboardSync:FireClient(player, {
				board = boardId,
				page = page,
				entries = entries,
				friends = group,
				mine = mine,
				names = names,
			})
		end,
	}))
	Remote.forgetOnLeave(limiter, opts.players)
end

return Leaderboards
