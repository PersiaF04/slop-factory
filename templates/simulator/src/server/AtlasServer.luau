--!strict
-- AtlasServer (#1756 E2): plays a Sky Atlas level. start(player, n) checks n is open (up to
-- the next unplayed level `at`, or the bonus cloud just past it), routes the player onto that
-- minigame and holds the level; the minigame reads its knobs with params(player, id) (E3).
-- The hub's finish listener, finished(), checks the goal, keeps the best stars, pays a first
-- clear in full and a replay Atlas.REPLAY; stars save by tostring(n) (no sparse arrays).
local AtlasServer = {}

AtlasServer.TTL = 900 -- seconds a started level waits for its run's finish
AtlasServer.HUB = table.freeze({ catch = "gust" }) -- a game's hub id, where it isn't its type

export type Deps = {
	atlas: any, -- AtlasEpisodes.new(Config.atlas)
	data: (player: any) -> any?, -- saves.get
	go: (player: any, id: string) -> (boolean, any?), -- GoMinigame onto that pad: ok, GoReply
	pay: (player: any, data: any, trains: number) -> (), -- un-multiplied Trains of Breeze
	push: (player: any, payload: any) -> (), -- AtlasSync: { at, stars, result? }
	now: () -> number,
}

-- The save's Atlas block, made on first touch.
function AtlasServer.state(data: any): { at: number, stars: { [string]: number } }
	data.atlas = data.atlas or { at = 1, stars = {} }
	return data.atlas
end

-- Whether level n may be started from this save.
function AtlasServer.open(atlas: any, data: any, n: any): boolean
	if type(n) ~= "number" or n < 1 or n % 1 ~= 0 or n > 1e7 then
		return false
	end
	local at = AtlasServer.state(data).at
	return n <= at or (n == at + 1 and atlas.level(n).kind == "bonus")
end

function AtlasServer.new(deps: Deps)
	local pending: { [any]: { level: any, started: number } } = {}
	local api = {}

	-- The Play intent: false and a reason (or the GoReply) when it can't start.
	function api.start(player: any, n: any): (boolean, any?)
		local data = deps.data(player)
		if not (data and AtlasServer.open(deps.atlas, data, n)) then
			return false, "locked"
		end
		local level = deps.atlas.level(n)
		pending[player] = { level = level, started = deps.now() } -- Go may start the run at once
		local ok, reply = deps.go(player, level.type)
		if not ok then
			pending[player] = nil
			return false, reply
		end
		return true, level
	end

	-- The level a minigame's run for this player plays (seed, difficulty, goal), else nil.
	function api.params(player: any, id: string): any?
		local p = pending[player]
		if not p or p.level.type ~= id or deps.now() - p.started > AtlasServer.TTL then
			return nil
		end
		local l = p.level
		return { n = l.n, seed = l.seed, difficulty = l.difficulty, goal = l.goal }
	end

	-- `run.metrics` has the goal's metric (time, score, lives), else the score counts. It must
	-- be a real number, a timed run inside the time since the level began, and not a loss.
	function api.finished(player: any, hubId: string, run: any): any?
		local id = AtlasServer.HUB[hubId] or hubId
		local p, data = pending[player], deps.data(player)
		if not (p and data and api.params(player, id)) then
			return nil
		end
		pending[player] = nil
		local level, g = p.level, p.level.goal
		local m = run.metrics or { score = run.score }
		local value, timed = m[g.metric], g.metric == "time"
		local fair = type(value) == "number" and value == value and value >= 0
		fair = fair and (not timed or value <= deps.now() - p.started + 1)
		local stars = if fair and run.outcome ~= "lose" then deps.atlas.stars(level, value) else 0
		local s, key = AtlasServer.state(data), tostring(level.n)
		local held = s.stars[key] or 0
		local reward = deps.atlas.reward(level, stars, held)
		if stars > held then
			s.stars[key] = stars
		end
		while s.stars[tostring(s.at)] do -- past every cleared level, bonus clouds included
			s.at += 1
		end
		if reward > 0 then
			deps.pay(player, data, reward)
		end
		local result = { n = level.n, stars = stars, best = math.max(stars, held), reward = reward }
		deps.push(player, { at = s.at, stars = s.stars, result = result })
		return result
	end

	function api.leave(player: any)
		pending[player] = nil
	end

	return api
end

return table.freeze(AtlasServer)
