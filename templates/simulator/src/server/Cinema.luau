--!strict
-- Cinema (#1216): the server's half of a cutscene. `play` sends a shared Cutscene beat to each
-- player with its anchor and length, and holds them for the beat: their root is anchored, so
-- they can't move and no push lands (the raid's gusts, the dune's storms). The hold ends when
-- the beat's time is up, when the client reports it skipped or finished (`done`), or when the
-- player leaves. A player already in a beat is never sent a second one over it. Deps are
-- injected so Lune specs run it.
local Cinema = {}

export type Deps = {
	beats: any, -- the shared Cutscene module
	fire: (player: any, id: string, anchor: any, length: number) -> (), -- the Cutscene remote
	root: (player: any) -> any?, -- the HumanoidRootPart, if the character has one
	delay: (seconds: number, fn: () -> ()) -> (), -- task.delay
	now: () -> number, -- os.clock
	log: ((player: any, name: string, value: number) -> ())?, -- analytics.custom
}

function Cinema.new(deps: Deps)
	local held: { [any]: { root: any?, froze: boolean, token: number, id: string, from: number } } =
		{}
	local tokens = 0
	local self = {}

	local function release(player: any, token: number?)
		local h = held[player]
		if h and (token == nil or h.token == token) then
			held[player] = nil
			if h.froze and h.root then -- only a root this hold anchored, never one anchored before
				h.root.Anchored = false
			end
		end
	end

	-- Play beat `id` at `anchor` for `players`; returns how many it started for.
	function self.play(players: { any }, id: string, anchor: any): number
		local beat = deps.beats.beat(id)
		if not beat then
			return 0
		end
		local length, started = deps.beats.length(beat), 0
		for _, player in players do
			if held[player] then
				continue
			end
			local root = deps.root(player)
			local froze = root ~= nil and not root.Anchored
			if froze then
				root.Anchored = true
			end
			tokens += 1
			local token = tokens
			held[player] = { root = root, froze = froze, token = token, id = id, from = deps.now() }
			deps.fire(player, id, anchor, length)
			if deps.log then
				deps.log(player, `Cutscene_{id}`, 1) -- the funnel's top: shown
			end
			deps.delay(length, function()
				if held[player] and held[player].token == token and deps.log then
					deps.log(player, `CutsceneWatched_{id}`, length)
				end
				release(player, token)
			end)
			started += 1
		end
		return started
	end

	-- The client skipped, or its shorter reduced-motion still ended: free them now. It only
	-- ever ends the player's own hold early, so a client sending it at will gains nothing.
	function self.done(player: any, skipped: boolean)
		local h = held[player]
		if h and deps.log then -- a skip logs the seconds watched before it
			local watched = math.floor((deps.now() - h.from) * 10) / 10
			deps.log(player, `Cutscene{if skipped then "Skipped" else "Watched"}_{h.id}`, watched)
		end
		release(player)
	end

	function self.held(player: any): boolean
		return held[player] ~= nil
	end

	function self.left(player: any)
		release(player)
	end

	return self
end

return Cinema
