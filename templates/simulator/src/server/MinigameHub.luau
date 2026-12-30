--!strict
-- MinigameHub (#1756 C5): the session server every minigame reports through. A game calls
-- begin(player, id) when a player joins a run, phase() as it moves (intro, tutorial, play),
-- finish() with the run's score; the hub sets and clears the `Minigame` attribute (the tour,
-- toasts and nudges yield to it), pushes Sync and Result to that player, records stats and
-- XP into the save (shared/MinigameStats), pays the run's rewards, raises the weekly board,
-- and routes the result card's Again / Leave. Deps keep it Lune-testable.
local MinigameHub = {}

export type Spec = {
	stars: { number }?, -- the score thresholds for 1, 2, 3 stars
	card: boolean?, -- true plays the shared ResultCard (a game with its own card leaves it off)
	again: ((player: any) -> ())?, -- start another run (the card's Again)
	leave: ((player: any) -> ())?, -- the game's own cleanup when a player leaves its session
}
export type Deps = {
	session: any, -- shared/MinigameSession
	stats: any, -- shared/MinigameStats
	data: (player: any) -> any?, -- saves.get
	push: (player: any, kind: string, payload: any) -> (), -- "sync" | "result" to that client
	pay: ((player: any, data: any, reward: any) -> ())?, -- one Reward through the economy
	board: ((id: string, week: number) -> any?)?, -- the weekly board (framework Leaderboards)
	defer: ((fn: () -> ()) -> ())?, -- task.spawn: board writes yield
	now: () -> number, -- os.time
	exit: ((player: any, id: string) -> ())?, -- any session exit (tutorial cleanup)
	trio: any?, -- server/Trio: every result moves the Daily Trio; rides the hub as api.trio
}

function MinigameHub.new(deps: Deps)
	local S = deps.session
	local specs: { [string]: Spec } = {}
	local at: { [any]: { id: string, phase: string } } = {}
	local listener: ((player: any, id: string, run: any) -> any?)? = nil
	local api = { trio = deps.trio }

	local function sync(player: any, id: string, phase: string, extra: { [string]: any }?)
		local payload: { [string]: any } = { id = id, phase = phase }
		local more: { [string]: any } = extra or {}
		for k, v in more do
			payload[k] = v
		end
		deps.push(player, "sync", payload)
	end

	-- A game lists itself once, with its stars and its Again / Leave handlers.
	function api.register(id: string, spec: Spec)
		specs[id] = spec
	end

	-- One finish listener (AtlasServer.finished): sees every run, may add `atlas` to its result.
	-- `params` (AtlasServer.params) lets a game outside the hub read its pending level's knobs.
	local paramsOf: ((player: any, id: string) -> any?)? = nil
	function api.onFinish(fn: (player: any, id: string, run: any) -> any?, params: any?)
		listener, paramsOf = fn, params
	end

	-- For a game that ends its runs itself (the obby): its level's params, and its report.
	function api.params(player: any, id: string): any?
		return if paramsOf then paramsOf(player, id) else nil
	end
	function api.report(player: any, id: string, run: any): any?
		return if listener then listener(player, id, run) else nil
	end

	-- The player joins a run of `id`: false when they're already in another one.
	function api.begin(player: any, id: string, phase: string?): boolean
		local busy = S.active(player)
		if busy and busy ~= id then
			return false
		end
		S.enter(player, id)
		at[player] = { id = id, phase = phase or "intro" }
		sync(player, id, at[player].phase)
		return true
	end

	-- A phase change (with `left`, `step` or `hud` riding along) for a player in `id`.
	function api.phase(player: any, id: string, phase: string, extra: { [string]: any }?)
		local cur = at[player]
		if cur and cur.id == id then
			cur.phase = phase
			sync(player, id, phase, extra)
		end
	end

	-- The run's end: stats, XP, rewards and the weekly board, then the result card.
	function api.finish(
		player: any,
		id: string,
		run: {
			score: number,
			outcome: string?,
			rewards: { any }?,
			metrics: { [string]: number }?,
		}
	): any?
		local cur, data = at[player], deps.data(player)
		if not (cur and cur.id == id and data) then
			return nil
		elseif cur.phase == "result" then -- already carded: a re-fired finish must not re-pay
			return nil
		end
		local spec: Spec = specs[id] or {}
		local result = deps.stats.record(
			data,
			{ id = id, score = run.score, outcome = run.outcome, spec = spec },
			deps.now()
		)
		result.rewards = run.rewards or {}
		result.card = spec.card == true
		for _, reward in result.rewards do
			if deps.pay then
				deps.pay(player, data, reward)
			end
		end
		local board = deps.board and deps.board(id, deps.stats.week(deps.now()))
		if board and result.score > 0 then
			local write = function()
				board.raise(player.UserId, result.score)
			end
			if deps.defer then
				deps.defer(write)
			else
				write()
			end
		end
		if deps.trio then
			deps.trio.run(player, result)
		end
		if listener then -- the Sky Atlas checks its level's goal and rides the result card
			result.atlas = listener(player, id, run)
		end
		cur.phase = "result"
		sync(player, id, "result")
		deps.push(player, "result", result)
		return result
	end

	-- The player is out of the session: the attribute clears and the client hears "closed".
	function api.leave(player: any)
		local cur = at[player]
		at[player] = nil
		if cur then
			S.leave(player, cur.id)
			local spec = specs[cur.id]
			if spec and spec.leave then
				spec.leave(player)
			end
			if deps.exit then
				deps.exit(player, cur.id)
			end
			sync(player, cur.id, "closed")
		end
	end

	-- The result card's buttons: Again restarts through the game, Leave ends the session.
	function api.intent(player: any, what: string)
		local cur = at[player]
		if not (cur and cur.phase == "result") then
			return
		end
		local spec = specs[cur.id]
		if what == "again" and spec and spec.again then
			cur.phase = "intro"
			spec.again(player)
		elseif what == "leave" then
			api.leave(player)
		end
	end

	-- PlayerRemoving: forget them without pushing to a client that's gone.
	function api.drop(player: any)
		at[player] = nil
	end

	function api.current(player: any): string?
		local cur = at[player]
		return cur and cur.phase
	end

	-- The id of the game the player's session is in, or nil: a game's own checks (Starfall's
	-- fall rescue) must not act on a player who is in another game's session.
	function api.game(player: any): string?
		local cur = at[player]
		return cur and cur.id
	end

	return api
end

return table.freeze(MinigameHub)
