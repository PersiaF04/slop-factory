-- RaceRound (#1862 R2): ready opens a FILL-second lobby, bots fill to RACERS at the
-- 3-2-1, positions feed the loop, and finishers card through deps.finish.
local RaceLoop = require("../templates/simulator/src/shared/RaceLoop")
local RaceRound = require("../templates/simulator/src/server/RaceRound")
local RaceSync = require("../templates/simulator/src/shared/RaceSync")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

local S, track = RaceTrack, RaceTracks[1]

local function rig(stalled: { [any]: boolean }?, broken: { [any]: boolean }?, choose: any?)
	local pushes, speeds, finishes, events, box, lastPos, progs = {}, {}, {}, {}, {}, nil, {}
	local round = RaceRound.new({
		S = S,
		track = track,
		choose = choose,
		hub = {
			begin = function(p)
				return p ~= "busy"
			end,
			current = function(p)
				return box.phases[p] -- the hub's phase; finish holds it at "result"
			end,
			leave = function(p)
				box.left[p] = true
			end,
		},
		solo = function(p)
			return p == "new" -- "new" is running its guided first race
		end,
		tutorial = function(_, ev)
			table.insert(events, ev)
		end,
		sync = function(lobbyMap, field, phase, extra)
			local loop = field and field.loop
			for p in lobbyMap do
				local more = RaceSync.fields(
					loop,
					"meadow",
					field and #field.racers or 0,
					loop and loop.racer(p),
					extra
				)
				more.phase = phase
				table.insert(pushes, more)
			end
		end,
		start = function(lobbyMap)
			local loop, racers = RaceLoop.new(S, track), {}
			for p in lobbyMap do
				table.insert(racers, p)
				loop.join(p)
			end
			while #racers < RaceRound.RACERS do
				local bot = {}
				table.insert(racers, bot)
				loop.join(bot, bot)
			end
			box.field = { loop = loop, racers = racers }
			return box.field
		end,
		pos = function(id, r)
			if stalled and stalled[id] then
				return nil -- a straggler reports no position (#1902 R5: the cap's DNF)
			end
			if r.bot then
				return lastPos -- the ghost bunches on the player: drafting stays in reach
			end
			lastPos = S.checkpoint(track, r.run.next) -- everyone flies the tube each tick
			return lastPos
		end,
		speed = function(p, m)
			speeds[p] = m
		end,
		prog = function(p, run)
			progs[p] = run.next -- RaceNext rides the pass (#1902 R14)
		end,
		finish = function(p, run)
			if broken and broken[p] then
				error("the store is down", 0) -- a finish throw must not strand the round
			end
			finishes[p] = run
			box.phases[p] = "result" -- MinigameHub.finish's cur.phase = "result"
			return { place = run.place, time = run.time }
		end,
	})
	box.phases, box.left, box.progs = {}, {}, progs
	return round, pushes, speeds, finishes, events, box
end

return function(t)
	t.test("ready fills the lobby, 3-2-1 starts, everyone cards", function()
		local round, pushes, speeds, finishes, _, box = rig()
		t.expect(round.ready("busy", 0) == false, "the hub vetoes a busy player")
		t.expect(round.boost("a", 0) == false, "no race, no boost")
		t.expect(round.ready("a", 0) and round.ready("b", 1), "both ready")
		t.expect(pushes[1].countdown == RaceRound.FILL, "fill countdown")
		local go = RaceRound.FILL + RaceRound.COUNT
		round.tick(RaceRound.FILL, 0.1)
		round.tick(go, 0.1) -- fill → count → racing
		t.expect(
			pushes[#pushes].phase == "racing"
				and pushes[#pushes].of == RaceRound.RACERS
				and RaceRound.RACERS == 8,
			"bots fill to eight"
		)
		local RaceBot = require("../templates/simulator/src/shared/RaceBot")
		t.expect(#RaceBot.NAMES >= RaceRound.RACERS - 1, "every bot seat has a name")
		for i = 1, S.CHECKPOINTS * S.LAPS + 2 do
			round.tick(go + i * 0.1, 0.1)
		end
		t.expect(finishes.a and finishes.b, "both finish")
		t.expect(pushes[#pushes].result and speeds.a == 1, "the card, the speed reset")
		t.expect(box.progs.a == 1, "RaceNext stamped through the finish (#1902 R14)")
		round.leave("a")
	end)

	t.test("a guided first run skips the fill and walks the steps", function()
		local round, pushes, _, finishes, events, box = rig()
		t.expect(round.ready("new", 0), "the pad readies the guided run")
		t.expect(pushes[#pushes].countdown == 0, "the fill is skipped")
		round.tick(0.1, 0.1)
		round.tick(3.2, 0.1) -- count → racing
		t.expect(pushes[#pushes].phase == "racing", "straight to racing")
		local r = box.field.loop.racer(box.field.racers[2])
		-- The ghost leads on the last stretch, so drafting stays in reach; the player flies
		-- all but the final checkpoint before the spend (#1756: one lap of LAPS, not three),
		-- at 0.2 s ticks so a second of slipstream lands well before the line.
		r.run.lap, r.run.next = S.LAPS, S.CHECKPOINTS
		for i = 1, S.CHECKPOINTS * S.LAPS - 2 do -- the 3.2 tick already passed ring 1
			round.tick(3.2 + i * 0.2, 0.2)
		end
		local seen = {}
		for _, e in events do
			seen[e] = true
		end
		t.expect(seen.steer and seen.ring and seen.draft, "steer, ring and draft reported")
		local now = 3.2 + (S.CHECKPOINTS * S.LAPS - 1) * 0.2
		t.expect(round.boost("new", now) and events[#events] == "boost", "a spend reports")
		for i = 1, 6 do
			round.tick(now + i * 0.1, 0.1)
		end
		local toldFinish = false
		for _, e in events do
			toldFinish = toldFinish or e == "finish"
		end
		t.expect(finishes.new and toldFinish, "the line reports finish and cards")
	end)

	t.test("an unfinished racer past the track's cap cards as a DNF (#1902 R5)", function()
		t.expect(S.cap(track) ~= RaceRound.TIMEOUT, "the track's cap, not the fallback")
		local round, _, _, finishes = rig({ still = true })
		round.ready("still", 0)
		round.tick(RaceRound.FILL, 0.1) -- the lobby closes, the count starts
		local go = RaceRound.FILL + RaceRound.COUNT
		round.tick(go, 0.1) -- the flag drops
		round.tick(go + S.cap(track) + 1, 0.1) -- the cap lands
		t.expect(finishes.still and finishes.still.dnf == true, "the cap DNFs the straggler")
	end)

	t.test("a throwing finish still ends the round and frees the seat (#1902 R6)", function()
		local round, pushes, speeds = rig(nil, { doomed = true })
		round.ready("doomed", 0)
		round.tick(RaceRound.FILL, 0.1)
		round.tick(RaceRound.FILL + RaceRound.COUNT, 0.1)
		for i = 1, S.CHECKPOINTS * S.LAPS + 2 do
			round.tick(RaceRound.FILL + RaceRound.COUNT + i * 0.1, 0.1)
		end
		t.expect(pushes[#pushes].phase == "result", "the result phase still syncs")
		t.expect(
			pushes[#pushes].result == nil and speeds.doomed == 1,
			"no card, but the speed resets"
		)
		t.expect(round.ready("doomed", 99), "the seat frees for the next round")
	end)

	local function runOut(round, t0: number): number -- race "a" to the finish line
		round.ready("a", t0)
		round.tick(t0 + RaceRound.FILL, 0.1)
		round.tick(t0 + RaceRound.FILL + RaceRound.COUNT, 0.1)
		local go = t0 + RaceRound.FILL + RaceRound.COUNT
		for i = 1, S.CHECKPOINTS * S.LAPS + 2 do
			round.tick(go + i * 0.1, 0.1)
		end
		return go + (S.CHECKPOINTS * S.LAPS + 2) * 0.1 -- the finish tick
	end

	t.test("the card holds: the pad can't rejoin; the hold auto-leaves (#1902 R8)", function()
		local round, _, _, _, _, box = rig()
		local fin = runOut(round, 0)
		t.expect(box.phases.a == "result", "the hub's phase holds at result")
		t.expect(round.ready("a", fin + 1) == false, "the park on the pad can't rejoin")
		t.expect(not box.left.a, "the card still holds")
		round.tick(fin + RaceRound.RESULT_HOLD, 0.1)
		t.expect(box.left.a == true, "RESULT_HOLD seconds closes the session")
	end)

	t.test("an intent during the hold answers the card — no auto-leave", function()
		local round, _, _, _, _, box = rig()
		local fin = runOut(round, 0)
		round.leave("a") -- the card's Leave (hub.intent → spec.leave)
		round.tick(fin + RaceRound.RESULT_HOLD, 0.1)
		t.expect(not box.left.a, "no second leave after the intent")
	end)

	t.test("the first ready picks the round's track and its cap bounds the race (#1756)", function()
		local picked, tiny = {}, { id = "tiny", radius = 16, points = {} }
		for _, q in { { 0, 0 }, { 100, 0 }, { 100, 100 } } do
			table.insert(tiny.points, { x = q[1], y = 300, z = q[2] })
		end
		local round, _, _, finishes = rig({ still = true }, nil, function(p)
			table.insert(picked, p)
			return tiny
		end)
		round.ready("still", 0)
		round.tick(RaceRound.FILL, 0.1)
		local go = RaceRound.FILL + RaceRound.COUNT
		round.tick(go, 0.1)
		round.tick(go + S.cap(tiny) + 1, 0.1) -- a minute: far inside the Grand Sky Tour's cap
		t.expect(#picked == 1 and picked[1] == "still", "the first ready chose once")
		t.expect(finishes.still and finishes.still.dnf == true, "the chosen track's cap DNFs")
	end)
end
