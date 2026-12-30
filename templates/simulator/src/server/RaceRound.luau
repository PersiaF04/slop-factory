--!strict
-- RaceRound (#1756 R2, #1862): the Kite Race on the tube. A pad touch is Ready — the
-- first one opens a FILL-second lobby, "Patchwork Pilots" bots fill it to RACERS, and
-- 3-2-1 starts the run. RaceLoop owns progress; deps carry the effects (positions,
-- speed, sync, the finish card). The first ready also picks the round's track through
-- deps.choose (RaceTrackGen.pick, #1756); without it the round races deps.track.
-- Pure state machine for Lune.
local RaceRound = {}

RaceRound.ID = "race"
-- Eight racers a field (Persia, 12-29: "yes make it 8 racers"); the lobby waits 20 s so more
-- real players land in one race before bots fill the rest. TIMEOUT is the fallback cap when
-- no track is wired: the longest generated lap (RaceTrackGen, ~25,000 studs) is ~190 s at
-- 130 studs/s, half again ~290 (#1756).
RaceRound.FILL, RaceRound.COUNT, RaceRound.RACERS, RaceRound.TIMEOUT = 20, 3, 8, 300
-- The result card waits for Again / Leave (#1902 R8): the disarm parks the racer back
-- on the pad, so without the hold its Touched rejoins the lobby under the card.
RaceRound.RESULT_HOLD = 10

local function dsq(a: any, b: any): number
	return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2
end

function RaceRound.new(deps: any)
	local tell = deps.tutorial or function() end -- a guided run's step events
	local solo = deps.solo or function() end -- true when `player`'s run is guided
	local phase = "idle" -- lobby | count | racing
	local lobby: { [any]: boolean } = {} -- readied players; the field while racing
	local field: any = nil -- deps.start's { loop, racers } for the running round
	local fillAt, t0, pushAt, seats = 0, 0, 0, 0
	local from: { [any]: any } = {} -- first sampled pos per player (the "steer" step)
	local drafted: { [any]: boolean } = {} -- the "draft" event reports once a run
	local resultAt: { [any]: number } = {} -- when each racer carded; the card's hold
	local track = deps.track -- the round's track: deps.choose re-picks it at each first ready
	local api = {}

	-- A pad touch joins the lobby; the first ready opens the fill. During the result
	-- hold the disarm's park on the pad must NOT rejoin (#1902 R8).
	function api.ready(player: any, now: number): boolean
		if lobby[player] then
			return true
		end
		if
			(phase ~= "idle" and phase ~= "lobby")
			or (deps.hub.current and deps.hub.current(player) == "result")
			or not deps.hub.begin(player, RaceRound.ID, "lobby")
		then
			return false
		end
		lobby[player] = true
		seats += 1
		phase = "lobby"
		if seats == 1 then
			track = if deps.choose then deps.choose(player) else track
			fillAt = now + RaceRound.FILL
			if solo(player) then
				fillAt = now -- a guided first run skips the fill
			end
		end
		deps.sync(lobby, nil, phase, { countdown = math.ceil(fillAt - now), ready = seats })
		return true
	end

	-- A finisher (or a straggler at the cap): deps.finish makes the card and pays;
	-- `dnf` marks a capped-out run so the card and the ghost treat it honestly.
	local function result(player: any, now: number, dnf: boolean?)
		local r, standings = field.loop.racer(player), {}
		for _, id in field.racers do
			local it = field.loop.racer(id)
			if it then
				local who = if it.bot
					then it.bot.name or "Pilot"
					elseif type(id) == "string" then id
					else id.DisplayName or id.Name
				standings[#standings + 1] = {
					place = field.loop.place(id),
					name = who,
					bot = it.bot ~= nil,
					you = id == player,
				}
			end
		end
		table.sort(standings, function(a, b)
			return a.place < b.place
		end)
		-- deps.finish can throw (a board store down, a pay step failing): the round
		-- must still end — a stuck "racing" is worse than a missing card (#1902 R6).
		local ok, card = pcall(deps.finish, player, {
			place = field.loop.place(player),
			time = now - t0,
			rings = r and r.rings or 0,
			dnf = dnf or nil,
			standings = standings,
		})
		if not ok then
			warn("Race finish:", card)
			card = nil
		end
		deps.sync({ [player] = true }, field, "result", { result = card })
		deps.speed(player, 1)
		lobby[player] = nil
		seats -= 1
		resultAt[player] = now
	end

	-- The 0.1 s tick: phase moves, positions sample into the loop through deps.pos,
	-- drafting counts, speed applies, and the round ends when the field is empty or
	-- the timeout hits. Syncs ride at most once a second.
	function api.tick(now: number, dt: number)
		-- The card's hold: RESULT_HOLD seconds without Again / Leave closes the
		-- session ("closed" returns the plaza HUD). Runs in every phase — the round
		-- itself is already idle once the last card lands.
		for player, at_ in resultAt do
			if now - at_ >= RaceRound.RESULT_HOLD then
				resultAt[player] = nil
				deps.hub.leave(player)
			end
		end
		if phase == "lobby" and now >= fillAt then
			field = deps.start(lobby) -- joins racers, tops up with bots
			phase, t0 = "count", now + RaceRound.COUNT
			deps.sync(lobby, field, phase, { countdown = RaceRound.COUNT })
		end
		if phase == "count" then
			if now < t0 then
				return
			end
			phase = "racing"
			deps.sync(lobby, field, phase)
		end
		if phase ~= "racing" then
			return
		end
		local loop = field.loop
		-- The cap is the track's own fair-run bound, not a fixed wall-clock: an
		-- unfinished racer past it DNFs (#1902 round 5 — racing ran for minutes).
		local cap = if track then deps.S.cap(track) else RaceRound.TIMEOUT
		for _, id in field.racers do
			local r = loop.racer(id)
			if r and not r.place then
				local pos = deps.pos(id, r, now, dt)
				if pos then
					if not r.bot then
						local seen = from[id]
						if seen == nil then
							from[id] = pos
						elseif seen ~= true and dsq(pos, seen) > 36 then
							from[id] = true
							tell(id, "steer") -- six studs off the line counts as steering
						end
					end
					local passed = loop.pass(id, pos)
					if passed == "finish" then
						loop.place(id)
					end
					if passed and not r.bot then
						tell(id, passed) -- "ring" | "finish"
						deps.prog(id, r.run) -- RaceNext/RaceLap: server truth (#1902 R14)
					end
				end
			end
		end
		loop.draft(dt)
		for player in lobby do
			deps.speed(player, loop.mult(player, now)) -- wiring dedups the attribute
			local r = loop.racer(player)
			if r then
				if not drafted[player] and r.draft >= deps.S.DRAFT_AFTER then
					drafted[player] = true
					tell(player, "draft")
				end
				if deps.S.finished(r.run) then
					result(player, now)
				end
			end
		end
		if seats == 0 or now - t0 > cap then
			local over = now - t0 > cap
			for player in lobby do
				result(player, now, over)
			end
			phase, field = "idle", nil
			from, drafted = {}, {}
		elseif now >= pushAt then
			pushAt = now + 1
			deps.sync(lobby, field, phase)
		end
	end

	-- A BOOST intent spends through the loop; a spend applies the burst at once.
	function api.boost(player: any, now: number): boolean
		local ok = phase == "racing" and field.loop.boost(player, now)
		if ok then
			deps.speed(player, field.loop.mult(player, now))
			tell(player, "boost")
		end
		return ok == true
	end

	-- The hub's spec.leave and the card's Leave land here; PlayerRemoving calls it too.
	function api.leave(player: any)
		resultAt[player] = nil -- an intent already answered the card
		if not lobby[player] then
			return
		end
		lobby[player] = nil
		seats -= 1
		from[player], drafted[player] = nil, nil
		if field then
			field.loop.drop(player)
		end
		deps.speed(player, 1)
		if phase == "lobby" and seats == 0 then
			phase = "idle"
		end
	end

	return api
end

return table.freeze(RaceRound)
