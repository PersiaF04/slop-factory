--!strict
-- HubLeaderboards (#1210): the server half of the hub leaderboards. It counts Breeze earned
-- and the Train tap streak into the save (shared/HubBoards decides both), writes a score
-- only when it grew, at most once a minute per player and on leave (UpdateAsync, so scores
-- only climb); board pages are read through a one-minute cache. Deps keep it Lune-testable;
-- nothing here runs per frame.
local HubLeaderboards = {}

export type Deps = {
	logic: any, -- ReplicatedStorage.Simulator.HubBoards
	Leaderboards: any, -- framework Leaderboards
	open: (id: string) -> any, -- the OrderedDataStore behind a board id
	existing: { [string]: any }, -- boards the server already built (topRebirths)
	currency: string, -- Config.train.currency
	window: number, -- Rules.COMBO.window: seconds a tap streak survives
	data: (player: any) -> any, -- saves.get
	analytics: any,
	now: () -> number, -- os.clock
}

function HubLeaderboards.new(deps: Deps)
	local L = deps.logic
	local boards = table.clone(deps.existing)
	for _, def in L.BOARDS do
		boards[def.id] = boards[def.id]
			or deps.Leaderboards.new(deps.open(def.id), {
				pageSize = L.TOP,
				maxPages = 1,
				ttl = 60,
				now = deps.now,
			})
	end
	local sent: { [any]: { [string]: number } } = {}
	local streaks: { [any]: any } = {}

	local self = { boards = boards }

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

	-- The minute's write pass over everyone in the server.
	function self.pass(players: { any })
		for _, player in players do
			self.flush(player)
		end
	end

	function self.leave(player: any)
		self.flush(player)
		sent[player], streaks[player] = nil, nil
	end

	return self
end

return HubLeaderboards
