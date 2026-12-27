--!strict
-- HubLeaderboards (#1210): the server half of the hub leaderboards. It counts Breeze earned
-- and the Train tap streak into the save (shared/HubBoards decides both), writes a score
-- only when it grew, at most once a minute per player and on leave (UpdateAsync, so scores
-- only climb). Reads are cached: board pages a minute, friends' scores five, each player's
-- friends once per join, names for the server's life. Service calls retry, then fail quiet.
-- Deps keep it Lune-testable; nothing here runs per frame.
local HubLeaderboards = {}

export type Deps = {
	logic: any, -- ReplicatedStorage.Simulator.HubBoards
	Leaderboards: any, -- framework Leaderboards
	open: (id: string) -> any, -- the OrderedDataStore behind a board id
	existing: { [string]: any }, -- boards the server already built (topRebirths)
	currency: string, -- Config.train.currency
	window: number, -- Rules.COMBO.window: seconds a tap streak survives
	data: (player: any) -> any, -- saves.get
	friendsOf: (userId: number) -> { number }, -- may yield and error
	infos: (userIds: { number }) -> { any }, -- GetUserInfosByUserIdsAsync: may yield and error
	analytics: any,
	now: () -> number, -- os.clock
	wait: (seconds: number) -> (), -- task.wait
}

HubLeaderboards.TRIES = 3 -- service calls: tries before failing quiet
HubLeaderboards.QUIET = 60 -- seconds names are not asked for after a failed lookup
HubLeaderboards.NAMES = 1000 -- cached names before the cache starts over

function HubLeaderboards.new(deps: Deps)
	local L = deps.logic
	local boards = table.clone(deps.existing)
	for _, def in L.BOARDS do
		boards[def.id] = boards[def.id]
			or deps.Leaderboards.new(deps.open(def.id), {
				pageSize = L.TOP,
				maxPages = 1,
				ttl = 60,
				friendsTtl = 300, -- up to FRIENDS reads per player: kept five minutes
				now = deps.now,
			})
	end
	local sent: { [any]: { [string]: number } } = {}
	local streaks: { [any]: any } = {}
	local friends: { [any]: { number } } = {}
	local names: { [string]: string }, named, quietUntil = {}, 0, 0
	local order = {} -- board id -> its place in BOARDS, the analytics value
	for i, def in L.BOARDS do
		order[def.id] = i
	end

	local function try(fn: (...any) -> any, ...: any): any -- a few tries, then nil
		for attempt = 1, HubLeaderboards.TRIES do
			local ok, result = pcall(fn, ...)
			if ok then
				return result
			elseif attempt < HubLeaderboards.TRIES then
				deps.wait(attempt)
			end
		end
		return nil
	end

	local self = { boards = boards, logic = L }

	-- Economy onChanged: a gain of the training currency adds to Top Breeze. An old save
	-- that never counted starts from the balance it had.
	function self.earned(player: any, balance: number, delta: any)
		local data, gain = deps.data(player), L.earned(delta, deps.currency)
		if data and gain > 0 then
			data.breezeEarned = (data.breezeEarned or math.max(0, balance - gain)) + gain
		end
	end

	-- A hands-on Train at `now` (server clock): the streak, and Best Combo when it beats it.
	function self.tapped(player: any, data: any, now: number)
		local streak = L.streak(streaks[player], now, deps.window)
		streaks[player] = streak
		if streak.count > (data.bestCombo or 0) then
			data.bestCombo = streak.count
		end
	end

	-- Writes the player's grown scores. A write in the same session is a new best: logged.
	function self.flush(player: any)
		local data = deps.data(player)
		if not data then
			return
		end
		local was = sent[player]
		local now: { [string]: number } = was or {}
		for _, item in L.due(was, L.scores(data)) do
			if boards[item.id].raise(player.UserId, item.score) then
				if was then
					deps.analytics.custom(player, "LeaderboardBest", item.score)
				end
				now[item.id] = item.score
			end
		end
		sent[player] = now
	end

	-- On join (yields): the player's friends, capped, for the Friends tab.
	function self.join(player: any)
		local ids = try(deps.friendsOf, player.UserId) or {}
		if player.Parent then -- still here after the yield
			friends[player] = table.move(ids, 1, math.min(#ids, L.FRIENDS), 1, {})
		end
	end

	-- The minute's write pass over everyone in the server.
	function self.pass(players: { any })
		for _, player in players do
			self.flush(player)
		end
	end

	function self.leave(player: any)
		self.flush(player)
		sent[player], streaks[player], friends[player] = nil, nil, nil
	end

	-- Names for userIds, keyed by userId string; one batched lookup for the missing ones.
	local function nameOf(ids: { number }): { [string]: string }
		if named > HubLeaderboards.NAMES then
			names, named = {}, 0
		end
		local missing = {}
		for _, id in ids do
			if not names[tostring(id)] then
				table.insert(missing, id)
			end
		end
		if #missing > 0 and deps.now() >= quietUntil then
			local infos = try(deps.infos, missing)
			if not infos then -- UserService is down: rows read Flyer, ask again in a minute
				quietUntil = deps.now() + HubLeaderboards.QUIET
			end
			for _, info in infos or {} do
				names[tostring(info.Id)], named = info.DisplayName, named + 1
			end
		end
		local out = {}
		for _, id in ids do
			out[tostring(id)] = names[tostring(id)]
		end
		return out
	end
	self.names = nameOf

	-- Options for Leaderboards.serve: friends, names and the panel funnel.
	self.serve = {
		friendsOf = function(player: any): { number }
			return friends[player] or {}
		end,
		names = nameOf,
		onRequest = function(player: any, boardId: string)
			deps.analytics.custom(player, "LeaderboardViewed", order[boardId] or 0)
		end,
	}

	return self
end

return HubLeaderboards
