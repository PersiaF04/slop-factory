-- Tangle duels on the server (#852 lane G): kites fly on the client, so two players tangle when
-- their characters (each kite's anchor) are within `reach` studs. The 1-second tick pairs free
-- players and settles duels that are over; a TangleTap intent is judged by the server's clock.
-- TangleDuel and the deps are injected so specs run under Lune.
local SpatialGrid = require("./SpatialGrid")

local Tangle = {}

export type Deps = {
	players: () -> { Player },
	at: (player: Player) -> { x: number, y: number, z: number }?, -- the character's root
	gain: (player: Player) -> number, -- one Train at the player's current gain
	pay: (player: Player, breeze: number) -> (),
	publish: (player: Player, state: { [string]: any }) -> (), -- TangleSync to one client
	advance: (player: Player, event: string) -> (),
	enter: (player: Player) -> boolean, -- true while the first-run lock owns them
	hub: () -> any, -- hub is late-bound
}

function Tangle.new(spec: any, TangleDuel: any, deps: Deps)
	local self, last, duels = {}, {}, {} :: { [Player]: any }
	local ids = {} :: { [number]: Player }

	local function startGuide(player: Player, now: number): boolean
		local easy, hub = TangleDuel.guided(spec), deps.hub()
		if duels[player] or not (hub and hub.begin(player, "tangle", "tutorial")) then
			return false
		end
		ids[player.UserId], last[player.UserId] = player, now
		duels[player] = { a = player.UserId, b = 0, start = now, spec = easy, guided = true }
		duels[player].taps = { [0] = TangleDuel.GUIDED_BOT }
		deps.publish(player, { state = "start", with = 0, start = now, period = easy.period })
		return true
	end
	local function finish(duel: any, winner: number?, breeze: number)
		for _, who in { duel.a, duel.b } do
			local player = ids[who]
			if player and duels[player] == duel then
				duels[player] = nil
				deps.publish(player, { state = "over", winner = winner, breeze = breeze })
			end
		end
	end

	local function settle(duel: any)
		local rules = duel.spec or spec
		local winner = TangleDuel.settle(rules, duel, 0)
		local player = winner and ids[winner]
		local breeze = if player and not duel.guided
			then select(2, TangleDuel.settle(rules, duel, deps.gain(player)))
			else 0
		if player and breeze > 0 then
			deps.pay(player, breeze)
		end
		if duel.guided then
			local who, accuracy = ids[duel.a], duel.taps[duel.a] or 0
			deps.advance(who, "finish")
			deps.hub().finish(who, "tangle", {
				score = math.floor(accuracy * 100 + 0.5),
				outcome = if winner == duel.a then "win" else "lose",
				rewards = {}, -- practice pays nothing: Again would farm it
			})
		end
		finish(duel, if player or duel.guided then winner else nil, breeze)
	end

	local function distance(p: any, q: any): number
		local dx, dy, dz = p.x - q.x, p.y - q.y, p.z - q.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end

	-- Settles duels that are over, then tangles free players within reach, paired
	-- in join order, each player in at most one duel.
	function self.tick(now: number)
		for _, duel in duels do
			if duel.guided and duel.taps[duel.a] == nil and now - duel.start >= 0.5 then
				deps.advance(ids[duel.a], "swing")
			end
			if TangleDuel.over(duel.spec or spec, duel, now) then
				settle(duel)
			end
		end
		local function guide(player: Player): boolean
			return deps.enter(player) and (startGuide(player, now) or true)
		end
		local free = {}
		for _, player in deps.players() do
			ids[player.UserId] = player
			local at = deps.at(player)
			if at and not duels[player] and not (deps.hub() and deps.hub().game(player)) then
				table.insert(free, { player = player, at = at })
			end
		end
		-- Bucket the free players on `reach`-sized cells: pairing checks the cells around
		-- each player instead of every other player (was O(#free^2) a tick, #1756).
		local grid = SpatialGrid.new(spec.reach)
		for i, p in free do
			grid.add(p.at, i)
		end
		local near = {}
		for i, p in free do
			-- Candidates in join order, same as the old i<j scan.
			local cand = {}
			for k = 1, grid.near(p.at, near) do
				if near[k] > i then
					table.insert(cand, near[k])
				end
			end
			table.sort(cand)
			for _, j in cand do
				if duels[p.player] then
					break
				end
				local q = free[j]
				local a, b = p.player.UserId, q.player.UserId
				if
					not duels[q.player]
					and TangleDuel.tangles(spec, a, b, distance(p.at, q.at), now, last)
				then
					local pGuided, qGuided = guide(p.player), guide(q.player)
					if not (pGuided or qGuided) then
						local duel = TangleDuel.start(a, b, now, last)
						duels[p.player], duels[q.player] = duel, duel
						deps.publish(p.player, { state = "start", with = b, start = now })
						deps.publish(q.player, { state = "start", with = a, start = now })
					end
				end
			end
		end
	end

	-- A TangleTap intent at the server's `now`. Returns ok and why not.
	function self.tap(player: Player, now: number): (boolean, string?)
		local duel = duels[player]
		if not duel then
			return false, "not tangled"
		end
		local rules = duel.spec or spec
		local ok, why = TangleDuel.tap(rules, duel, player.UserId, now)
		if ok and duel.guided then
			deps.advance(player, "swing") -- a fast tap may beat the first server tick
			deps.advance(player, "tap")
		end
		if ok and TangleDuel.over(rules, duel, now) then
			settle(duel)
		end
		return ok, why
	end

	self.guide = startGuide
	-- A player who leaves mid-duel ends it with no winner; their cooldown is forgotten.
	function self.leave(player: Player)
		local duel = duels[player]
		if duel then
			duels[player] = nil
			finish(duel, nil, 0)
		end
		last[player.UserId], ids[player.UserId] = nil, nil
	end
	return self
end

return Tangle
