-- Kite skydiving on the server (#1167): each player's dive, judged from the server's own samples
-- of the character. The jump pad's prompt starts a dive only beside the pad; the server moves
-- the character to the drop, and grades the flare by the height it sees when the intent lands.
-- (The next part samples the fall each frame and pays the landing.) The client sends only
-- "start" (the prompt) and "flare"; it never claims a ring, a grade or a reward.
-- Skydive, DiveScore and the deps are injected so specs run under Lune.
local KiteDive = {}

export type V = { x: number, y: number, z: number }
export type Deps = {
	jump: () -> V?, -- the jump pad on the `from` island, once the map is up
	land: () -> V?, -- the hub's target pad
	at: (player: Player) -> V?, -- the character's root, as the server sees it
	place: (player: Player, drop: V, land: V) -> (), -- moves the character to the drop
	now: () -> number,
	seed: () -> number,
	gain: (player: Player) -> number, -- one Train at the player's current gain
	pay: (player: Player, breeze: number) -> (),
	name: (player: Player) -> string,
	send: (player: Player, kind: string, payload: any) -> (), -- DiveSync to one player
	broadcast: (kind: string, payload: any) -> (), -- DiveSync to everyone
}

KiteDive.STAND = 8 -- studs over the pad the character's root stands when on it
KiteDive.STILL = 0.75 -- seconds without falling that mean the character has come to rest
KiteDive.RATE = 2 -- studs/s of movement (any way) that still counts as at rest

-- How a dive stands at the sample `at`: "landed" once at rest on the target pad, "out" at rest
-- off it, below its level or past the limit, else nil while it goes on.
function KiteDive.settle(spec: any, land: V, at: V, still: number, elapsed: number): string?
	local dx, dy, dz = at.x - land.x, at.y - land.y, at.z - land.z
	if dy < -KiteDive.STAND or elapsed > spec.limit then
		return "out"
	elseif still < KiteDive.STILL then
		return nil
	end
	local on = dy <= KiteDive.STAND and dx * dx + dz * dz <= spec.pad * spec.pad
	return if on then "landed" else "out"
end

function KiteDive.new(spec: any, Skydive: any, DiveScore: any, deps: Deps)
	local self, runs, ready, dives = {}, {} :: { [Player]: any }, {} :: { [Player]: number }, {}

	-- The prompt's start, beside the jump pad and off cooldown. Returns ok and why not.
	function self.start(player: Player): (boolean, string?)
		local at, jump, land, now = deps.at(player), deps.jump(), deps.land(), deps.now()
		if runs[player] then
			return false, "already diving"
		elseif not (at and jump and land) then
			return false, if at then "no pads yet" else "no character"
		elseif (ready[player] or 0) > now then
			deps.send(player, "wait", math.ceil(ready[player] - now))
			return false, "cooling down"
		end
		local dx, dy, dz = at.x - jump.x, at.y - jump.y, at.z - jump.z
		if math.sqrt(dx * dx + dy * dy + dz * dz) > spec.pad + KiteDive.STAND then
			return false, "not on the jump pad"
		end
		local seed = deps.seed()
		local drop = Skydive.drop(spec, land, jump)
		local path = Skydive.path(spec, drop, land, seed)
		runs[player] = { land = land, path = path, passed = {}, count = 0, t0 = now, still = 0 }
		deps.place(player, drop, land)
		deps.send(player, "start", { seed = seed, drop = drop, land = land })
		return true, nil
	end

	-- The flare intent: graded by the height the server sees now, once a dive.
	function self.flare(player: Player): string?
		local run, at = runs[player], deps.at(player)
		if not run or run.flare or not at then
			return nil
		end
		run.flare = at.y - run.land.y
		local grade = DiveScore.grade(spec, run.flare)
		deps.send(player, "flare", grade)
		return grade
	end

	function self.cancel(player: Player, why: string)
		if runs[player] then
			runs[player] = nil
			deps.send(player, "end", { cancelled = why })
		end
	end

	-- The board as it stands now (old dives dropped), for a player who joins.
	function self.board(): { any }
		dives = DiveScore.recent(spec, dives, nil, deps.now())
		return DiveScore.top(spec, dives)
	end

	function self.leave(player: Player)
		runs[player], ready[player] = nil, nil
	end
	return self
end

return KiteDive
