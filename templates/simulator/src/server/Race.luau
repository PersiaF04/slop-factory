--!strict
-- Kite Race (#888): racers join while `Rules.race`'s lobby window is open, then fly the seeded
-- course — hazards slow, rings boost. The server owns progress (integrated per tick), hits and
-- the podium; deps are injected so specs run under Lune. Clients get the same state to predict.
local Race = {}

Race.SLOW = 2 -- seconds a hazard hit halves a racer's speed
Race.BOOST = 3 -- seconds a ring pays one-and-a-half speed

export type Deps = {
	publish: (player: any, state: any) -> (),
	pay: (player: any, place: number) -> (),
}
-- publish pushes RaceSync state for the HUD; pay hands the podium prize to the gain path.

function Race.new(config: any, Rules: any, course: any, deps: Deps)
	local spec = Rules.minigames(config).race
	local prizes = Rules.racePrizes(config)
	local self = {}
	local phase = "idle" -- idle -> lobby -> racing -> idle
	local racers: { [any]: any } = {}
	local placed = 0 -- finish order: each finisher takes the next place
	local started, last, sentPhase = 0, 0, "" -- idle ticks don't republish

	local function tell(player: any, at: number)
		local state = { phase = phase, left = select(2, Rules.race(config, at)) }
		if phase == "racing" then
			local r = racers[player]
			if r then
				state.you = { dist = r.dist, lane = r.lane, alt = r.alt, place = r.place }
				state.you.slow, state.you.boost = (r.slowUntil or 0) > at, (r.boostUntil or 0) > at
			end
			state.board = {}
			for player2, r2 in racers do
				table.insert(state.board, { player = player2, dist = r2.dist })
			end
			table.sort(state.board, function(a, b)
				return a.dist > b.dist
			end)
		end
		deps.publish(player, state)
	end

	-- A hazard/ring check over the track span a racer just covered, on their lane and height.
	local function sweep(r: any, from: number, to: number, at: number)
		for _, set in
			{
				{ course.obstacles, "slowUntil", Race.SLOW },
				{ course.rings, "boostUntil", Race.BOOST },
			}
		do
			for _, o in set[1] do
				if
					o.dist > from
					and o.dist <= to
					and o.lane == r.lane
					and o.alt == r.alt
					and not r.hit[o]
				then
					r.hit[o], r[set[2] :: string] = true, at + set[3]
				end
			end
		end
	end

	function self.tick(at: number, players: { any })
		local open = Rules.race(config, at)
		if phase == "idle" and open then
			phase = "lobby"
		elseif phase == "lobby" and not open then
			phase, started, last = "racing", at, at
		end
		if phase == "racing" then
			local dt = at - last
			last = at
			local cutoff, pending = started + spec.course / spec.speed * 2, false
			for player, r in racers do
				if not r.place and at <= cutoff then
					pending = true
					local rate = spec.speed
					if (r.slowUntil or 0) > at then
						rate *= 0.5
					elseif (r.boostUntil or 0) > at then
						rate *= 1.5
					end
					local from = r.dist
					r.dist = math.min(spec.course, r.dist + rate * dt)
					sweep(r, from, r.dist, at)
					if r.dist >= spec.course then
						placed += 1
						r.place = placed
						if prizes.prizes[r.place] then
							deps.pay(player, r.place)
						end
					end
				end
			end
			if not pending then
				phase, racers, placed = "idle", {}, 0
			end
		end
		-- Live phases republish every tick (the countdown and the board move); idle only
		-- republishes on the transition out of racing, so quiet servers stay quiet.
		if phase ~= "idle" or sentPhase ~= phase then
			for _, player in players do
				tell(player, at)
			end
		end
		sentPhase = phase
	end

	function self.join(player: any, at: number): boolean
		if phase ~= "lobby" or racers[player] then
			return false
		end
		racers[player] = { dist = 0, lane = (spec.lanes + 1) // 2, alt = 1, hit = {}, place = nil }
		tell(player, at)
		return true
	end

	function self.leave(player: any)
		racers[player] = nil
	end

	-- A steering intent; the server clamps. Lobby steers pick a start lane and height.
	function self.steer(player: any, lane: number, alt: number, at: number)
		local r = racers[player]
		if not r or r.place then
			return
		end
		r.lane = math.clamp(math.floor(lane), 1, spec.lanes)
		r.alt = math.clamp(math.floor(alt), 0, 2)
		tell(player, at)
	end

	return self
end

return Race
