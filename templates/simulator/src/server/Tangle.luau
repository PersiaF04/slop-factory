-- Tangle duels on the server (#852 lane G): kites fly on the client, so two players tangle when
-- their characters (each kite's anchor) are within `reach` studs. The 1-second tick pairs free
-- players and settles duels that are over; a TangleTap intent is judged by the server's clock.
-- TangleDuel and the deps are injected so specs run under Lune.
local Tangle = {}

export type Deps = {
	players: () -> { Player },
	at: (player: Player) -> { x: number, y: number, z: number }?, -- the character's root
	gain: (player: Player) -> number, -- one Train at the player's current gain
	pay: (player: Player, breeze: number) -> (),
	publish: (player: Player, state: { [string]: any }) -> (), -- TangleSync to one client
}

function Tangle.new(spec: any, TangleDuel: any, deps: Deps)
	local self, last, duels = {}, {}, {} :: { [Player]: any }
	local ids = {} :: { [number]: Player }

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
		local winner = TangleDuel.settle(spec, duel, 0)
		local player = winner and ids[winner]
		local breeze = if player
			then select(2, TangleDuel.settle(spec, duel, deps.gain(player)))
			else 0
		if player and breeze > 0 then
			deps.pay(player, breeze)
		end
		finish(duel, if player then winner else nil, breeze)
	end

	local function distance(p: any, q: any): number
		local dx, dy, dz = p.x - q.x, p.y - q.y, p.z - q.z
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end

	-- Settles duels that are over, then tangles free players within reach, paired
	-- in join order, each player in at most one duel.
	function self.tick(now: number)
		for _, duel in duels do
			if TangleDuel.over(spec, duel, now) then
				settle(duel)
			end
		end
		local free = {}
		for _, player in deps.players() do
			ids[player.UserId] = player
			local at = deps.at(player)
			if at and not duels[player] then
				table.insert(free, { player = player, at = at })
			end
		end
		for i, p in free do
			for j = i + 1, #free do
				local q = free[j]
				local a, b = p.player.UserId, q.player.UserId
				if
					not duels[p.player]
					and not duels[q.player]
					and TangleDuel.tangles(spec, a, b, distance(p.at, q.at), now, last)
				then
					local duel = TangleDuel.start(a, b, now, last)
					duels[p.player], duels[q.player] = duel, duel
					deps.publish(p.player, { state = "start", with = b, start = now })
					deps.publish(q.player, { state = "start", with = a, start = now })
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
		local ok, why = TangleDuel.tap(spec, duel, player.UserId, now)
		if ok and TangleDuel.over(spec, duel, now) then
			settle(duel)
		end
		return ok, why
	end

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
