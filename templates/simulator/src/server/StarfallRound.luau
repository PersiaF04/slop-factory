--!strict
-- Starfall Catch rounds (#1756 S2): on-demand 45 s rounds through the MinigameHub. Drops come
-- from Starfall.round(seed), so the client draws them from the seed and the server holds no
-- star parts; a claimed catch is checked against the schedule and the player's position.
local StarfallRound = {}

StarfallRound.ID = "catch"
StarfallRound.COUNTDOWN = 3 -- seconds of 3-2-1 before the first drop
StarfallRound.HIGH = 56 -- studs a drop starts above the bowl floor: over the vents' top (48)
StarfallRound.REACH = 4 -- studs from a drop that count as a catch (plus the touch magnet)
StarfallRound.PAY = 2 -- Breeze per point at the end of a round
-- Seconds of clock skew and lag the height check forgives: a client claims at the edge of its
-- own window, and a drop falls HIGH / FALL studs a second, so a 0.13 s skew alone failed every
-- catch in a Studio playtest. The side-on reach stays exact.
StarfallRound.SLACK = 0.35

export type Deps = {
	Starfall: any, -- shared/Starfall
	hub: any, -- server/MinigameHub
	where: (player: any) -> { number }?, -- { x, y, z }: the root in bowl space (y up from the floor)
	touch: (player: any) -> boolean, -- the player's on a touch device (the magnet)
	currency: string, -- what a round pays in (Config.train.currency)
	seed: () -> number, -- a fresh round seed
	now: (() -> number)?, -- the clock claims use (workspace:GetServerTimeNow), else os.time
	exit: ((player: any) -> ())?, -- moves a player out of the bowl when they leave
	-- A Sky Atlas level this player's next round plays (#1756 E3): its seed and difficulty.
	atlas: ((player: any) -> { seed: number, difficulty: number }?)?,
	advance: ((player: any, event: string) -> boolean)?, -- the first run's TutorialScript events
}

-- Where drop `d` is at `now` ({ x, y, z }) in a round that started at `t0`, or nil when it
-- isn't falling.
function StarfallRound.at(S: any, d: any, t0: number, now: number): { number }?
	local age = now - (t0 + d.at)
	if age < 0 or age > S.FALL + 0.3 then -- 0.3 s of grace after it lands, for latency
		return nil
	end
	return { d.x, math.max(0, StarfallRound.HIGH * (1 - age / S.FALL)), d.z }
end
function StarfallRound.new(deps: Deps)
	local S, hub = deps.Starfall, deps.hub
	local runs: { [any]: any } = {}
	local api = {}
	local function hudOf(run: any, now: number): any
		local c = run.chain
		return {
			score = c.score,
			caught = c.caught,
			chain = c.chain,
			mult = S.mult(c.chain),
			left = math.max(0, math.ceil(run.t0 + run.round - now)),
			stunned = c.stunned ~= nil and now < c.stunned,
		}
	end
	-- A new round for `player` (from Go or the result card's Again): false if they're busy.
	function api.start(player: any, now: number, guided: boolean?): boolean
		local level = deps.atlas and deps.atlas(player)
		local seed, d = if level then level.seed else deps.seed(), level and level.difficulty
		local tutorial = guided == true
		if not runs[player] and not hub.begin(player, StarfallRound.ID, "intro") then
			return false
		end
		runs[player] = {
			seed = seed,
			difficulty = d,
			t0 = now + StarfallRound.COUNTDOWN,
			drops = if tutorial then S.guided(seed) else S.round(seed, d),
			taken = {},
			chain = { chain = 0, score = 0, caught = 0 },
			phase = "intro",
			guided = tutorial,
			round = if tutorial then S.GUIDED.round else S.ROUND,
		}
		hub.phase(
			player,
			StarfallRound.ID,
			"intro",
			{ left = StarfallRound.COUNTDOWN, seed = seed, difficulty = d, guided = tutorial }
		)
		return true
	end
	-- A claimed catch of drop `i`: true when the schedule and the position both agree.
	function api.claim(player: any, i: number, now: number): boolean
		local run = runs[player]
		local d = run and run.phase == "play" and run.drops[i]
		if not d or run.taken[i] then
			return false
		end
		local fq, fp = StarfallRound.at(S, d, run.t0, now), deps.where(player)
		if fq == nil or fp == nil then
			return false
		end
		local q: { number }, p: { number } = fq :: { number }, fp :: { number }
		local reach = StarfallRound.REACH
			+ (if deps.touch(player) then S.MAGNET.touch else S.MAGNET.mouse)
		local dx, dz = p[1] - q[1], p[3] - q[3]
		local tall = reach + 3 + StarfallRound.HIGH / S.FALL * StarfallRound.SLACK
		if dx * dx + dz * dz > reach * reach or math.abs(p[2] - q[2]) > tall then
			return false
		end
		local before = run.chain.caught
		run.chain, run.taken[i] = S.catch(run.chain, d.kind, now, p[2]), true
		local caught = run.chain.caught > before or d.kind == "shard"
		if caught and run.guided and deps.advance then
			deps.advance(player, "catch")
			if run.chain.chain >= 3 then
				deps.advance(player, "streak")
			end
		end
		return caught
	end
	-- Once a second: the countdown opens play, the HUD updates, time ends the round.
	function api.tick(now: number)
		for player, run in runs do
			if run.phase == "intro" and now >= run.t0 then
				run.phase = "play"
				hub.phase(
					player,
					StarfallRound.ID,
					"play",
					{ seed = run.seed, difficulty = run.difficulty, guided = run.guided }
				)
			end
			if run.phase == "play" then
				if now >= run.t0 + run.round then
					run.phase = "result"
					if run.guided and deps.advance then
						run.tutorialDone = deps.advance(player, "finish") == true
					end
					local score = run.chain.score
					hub.finish(player, StarfallRound.ID, {
						score = score,
						outcome = "done",
						metrics = { score = run.chain.caught }, -- the Atlas goal: stars caught
						rewards = if score > 0
							then { { currency = deps.currency, amount = score * StarfallRound.PAY } }
							else {},
					})
				else
					hub.phase(player, StarfallRound.ID, "play", { hud = hudOf(run, now) })
				end
			end
		end
	end
	function api.leave(player: any)
		runs[player] = nil
		if deps.exit then
			deps.exit(player)
		end
	end
	hub.register(StarfallRound.ID, {
		stars = S.STARS,
		card = true,
		again = function(player)
			local retry = runs[player] and runs[player].guided and not runs[player].tutorialDone
			runs[player] = nil
			api.start(player, if deps.now then deps.now() else os.time(), retry == true)
		end,
		leave = api.leave,
	})
	return api
end

return table.freeze(StarfallRound)
