--!strict
-- RaceRound (#1756 R2, #1862): the Kite Race on the tube. A pad touch is Ready — the
-- first one opens a FILL-second lobby, "Patchwork Pilots" bots fill it to RACERS, and
-- 3-2-1 starts the run. RaceLoop owns progress; deps carry the effects (positions,
-- speed, sync, the finish card). Pure state machine for Lune.
local RaceRound = {}

RaceRound.ID = "race"
RaceRound.FILL, RaceRound.COUNT, RaceRound.RACERS, RaceRound.TIMEOUT = 15, 3, 4, 300

function RaceRound.new(deps: any)
	local phase = "idle" -- lobby | count | racing
	local lobby: { [any]: boolean } = {} -- readied players; the field while racing
	local field: any = nil -- deps.start's { loop, racers } for the running round
	local fillAt, t0, pushAt, seats = 0, 0, 0, 0
	local api = {}

	-- A pad touch joins the lobby; the first ready opens the fill.
	function api.ready(player: any, now: number): boolean
		if lobby[player] then
			return true
		end
		if
			(phase ~= "idle" and phase ~= "lobby")
			or not deps.hub.begin(player, RaceRound.ID, "lobby")
		then
			return false
		end
		lobby[player] = true
		seats += 1
		phase = "lobby"
		if seats == 1 then
			fillAt = now + RaceRound.FILL
		end
		deps.sync(lobby, nil, phase, { countdown = math.ceil(fillAt - now), ready = seats })
		return true
	end

	-- A finisher (or a straggler at timeout): deps.finish makes the card and pays.
	local function result(player: any, now: number)
		local r = field.loop.racer(player)
		deps.sync({ [player] = true }, field, "result", {
			result = deps.finish(player, {
				place = field.loop.place(player),
				time = now - t0,
				rings = r and r.rings or 0,
			}),
		})
		deps.speed(player, 1)
		lobby[player] = nil
		seats -= 1
	end

	-- The 0.1 s tick: phase moves, positions sample into the loop through deps.pos,
	-- drafting counts, speed applies, and the round ends when the field is empty or
	-- the timeout hits. Syncs ride at most once a second.
	function api.tick(now: number, dt: number)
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
		for _, id in field.racers do
			local r = loop.racer(id)
			if r and not r.place then
				local pos = deps.pos(id, r, now, dt)
				if pos then
					loop.pass(id, pos)
				end
			end
		end
		loop.draft(dt)
		for player in lobby do
			deps.speed(player, loop.mult(player, now)) -- wiring dedups the attribute
			local r = loop.racer(player)
			if r and deps.S.finished(r.run) then
				result(player, now)
			end
		end
		if seats == 0 or now - t0 > RaceRound.TIMEOUT then
			for player in lobby do
				result(player, now)
			end
			phase, field = "idle", nil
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
		end
		return ok == true
	end

	-- The hub's spec.leave and the card's Leave land here; PlayerRemoving calls it too.
	function api.leave(player: any)
		if not lobby[player] then
			return
		end
		lobby[player] = nil
		seats -= 1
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
