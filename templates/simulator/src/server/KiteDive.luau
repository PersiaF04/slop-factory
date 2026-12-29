-- Kite skydiving on the server (#1167): each player's dive, judged from the server's own samples
-- of the character. The jump pad's prompt starts a dive only beside the pad; the server moves
-- the character to the drop and from then on watches it fall: a ring counts when a sampled step
-- goes down through it, a move faster than a fair dive ends the run unpaid, the flare is graded
-- by the height the server sees when the intent lands, and the landing pays once. The client
-- sends only "start" (the prompt) and "flare"; it never claims a ring, a grade or a reward.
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
	session: any?, -- shared/MinigameSession: marks the diver "in a game" (plaza HUD hides)
	-- The Sky Atlas (#1756 E3): a pending level's params, and the dive's report when it ends.
	atlas: ((player: Player) -> any?)?,
	report: ((player: Player, run: any) -> ())?,
}

KiteDive.STAND = 8 -- studs over the pad the character's root stands when on it
KiteDive.STILL = 0.75 -- seconds without falling that mean the character has come to rest
KiteDive.RATE = 2 -- studs/s of movement (any way) that still counts as at rest

-- A Sky Atlas level's dive at difficulty d: a higher drop, blown further off the pad, with
-- the time limit stretched to match. Rings and flare bands stay, so the client's path holds.
function KiteDive.level(spec: any, d: number): any
	local s = table.clone(spec)
	s.height, s.drift = spec.height * (1 + 0.08 * d), spec.drift * (1 + 0.12 * d)
	s.limit = spec.limit * (1 + 0.08 * d)
	return s
end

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
		local level = deps.atlas and deps.atlas(player)
		local s = if level then KiteDive.level(spec, level.difficulty) else spec
		local seed = if level then level.seed else deps.seed()
		local drop = Skydive.drop(s, land, jump)
		local path = Skydive.path(spec, drop, land, seed)
		runs[player] = { land = land, path = path, passed = {}, count = 0, t0 = now, still = 0 }
		runs[player].spec, runs[player].level = s, level
		if deps.session then
			deps.session.enter(player, "dive")
		end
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

	local function finish(player: Player, run: any, landed: boolean)
		runs[player] = nil
		if deps.session then
			deps.session.leave(player, "dive")
		end
		local now = deps.now()
		ready[player] = now + spec.cooldown
		local result =
			{ rings = run.count, grade = DiveScore.grade(spec, run.flare), landed = landed }
		if run.level and deps.report then
			local score = DiveScore.score(result)
			deps.report(player, { score = score, outcome = "done", metrics = { score = score } })
		end
		local breeze = DiveScore.payout(spec, result, deps.gain(player))
		if breeze > 0 then
			deps.pay(player, breeze)
		end
		local entry = { name = deps.name(player), score = DiveScore.score(result), at = now }
		dives = DiveScore.recent(spec, dives, entry, now)
		deps.send(player, "end", {
			rings = run.count,
			of = spec.rings.count,
			grade = result.grade,
			landed = landed,
			breeze = breeze,
		})
		deps.broadcast("board", DiveScore.top(spec, dives))
	end

	function self.cancel(player: Player, why: string)
		local run = runs[player]
		if run then
			runs[player] = nil
			if run.level and deps.report then
				deps.report(player, { score = 0, outcome = "lose" })
			end
			if deps.session then
				deps.session.leave(player, "dive")
			end
			deps.send(player, "end", { cancelled = why })
		end
	end

	-- Each server frame: sample every diver. A sample that has not moved since the last one is no
	-- news (replication is slower than the frame), so steps and speed are judged between fresh
	-- samples over the time since the last fresh one.
	function self.step(dt: number)
		local now = deps.now()
		for player, run in runs do
			local at, elapsed = deps.at(player), now - run.t0
			if not at then
				self.cancel(player, "no character")
				continue
			elseif elapsed < Skydive.GRACE then
				continue -- the drop is still replicating
			end
			local last = run.last
			run.gap = (run.gap or 0) + dt
			if not last then
				run.last, run.gap = at, 0
			elseif at.x ~= last.x or at.y ~= last.y or at.z ~= last.z then
				if not Skydive.plausible(spec, last, at, run.gap) then
					self.cancel(player, "too fast")
					continue
				end
				for i, ring in run.path do
					if not run.passed[i] and Skydive.crosses(last, at, ring, spec.rings.radius) then
						run.passed[i], run.count = true, run.count + 1
						deps.send(player, "ring", i)
					end
				end
				local dx, dy, dz = at.x - last.x, at.y - last.y, at.z - last.z
				local resting = math.sqrt(dx * dx + dy * dy + dz * dz) < KiteDive.RATE * run.gap
				run.still = if resting then run.still + run.gap else 0
				run.last, run.gap = at, 0
			end
			local still = run.still + run.gap -- no news counts as rest: a body at rest goes quiet
			local outcome = KiteDive.settle(run.spec, run.land, at, still, elapsed)
			if outcome then
				finish(player, run, outcome == "landed")
			end
		end
	end

	-- The board as it stands now (old dives dropped), for a player who joins.
	function self.board(): { any }
		dives = DiveScore.recent(spec, dives, nil, deps.now())
		return DiveScore.top(spec, dives)
	end

	function self.leave(player: Player)
		runs[player], ready[player] = nil, nil
		if deps.session then
			deps.session.leave(player, "dive")
		end
	end
	return self
end

return KiteDive
