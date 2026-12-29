-- RaceLoop (#1862 R2): pass ticks the meter a RING_FILL and "finish" on the last lap,
-- drafting counts close-behind seconds and drips DRAFT_FILL, boost spends the cost,
-- and place orders by RaceTrack.ahead.
local RaceLoop = require("../templates/simulator/src/shared/RaceLoop")
local RaceTrack = require("../templates/simulator/src/shared/RaceTrack")
local RaceTracks = require("../templates/simulator/src/shared/RaceTracks")

local S, track = RaceTrack, RaceTracks[1]
local function at(u: number)
	return S.at(track, u)
end
local function cp(k: number)
	return S.checkpoint(track, k)
end

return function(t)
	t.test("a checkpoint pass ticks the meter; the last one finishes", function()
		local l = RaceLoop.new(S, track)
		l.join("a")
		t.expect(l.pass("a", cp(1), 0) == "ring", "the ring")
		t.expect(math.abs(l.racer("a").meter - S.RING_FILL) < 1e-9, "RING_FILL")
		t.expect(l.pass("a", cp(1), 0) == nil, "no double count")
		t.expect(l.pass("a", at(0.5), 0) == nil, "out of the tube doesn't count")
		for k = 2, S.CHECKPOINTS * S.LAPS do -- fly the whole race in checkpoints
			l.pass("a", cp((k - 1) % S.CHECKPOINTS + 1), k)
		end
		t.expect(l.place("a") == 1, "the finish places")
	end)

	t.test("field lists the roster: bots carry u, players carry a name (#1902 R12)", function()
		local l = RaceLoop.new(S, track)
		l.join({ Name = "Pilot1" })
		l.join("b", { name = "Rookie", u = 1.25 })
		local f = l.field("Pilot1")
		t.expect(#f == 2, "both racers listed")
		local mine, bot = f[1], f[2]
		t.expect(mine.name == "Pilot1" and mine.self and not mine.bot, "the player marks self")
		t.expect(
			bot.name == "Rookie" and bot.bot and bot.u == 1.25 and not bot.self,
			"the bot carries its spline u"
		)
		t.expect(mine.next == 1 and mine.lap == 1, "progress rides along")
	end)

	t.test("drafting counts close-behind seconds and fills the meter", function()
		local l = RaceLoop.new(S, track)
		l.join("a")
		l.join("b")
		l.pass("a", cp(1), 0)
		l.pass("a", cp(2), 0)
		l.pass("b", cp(1), 0)
		l.racer("a").pos, l.racer("b").pos = cp(3), cp(2) -- a ahead of b, a pip apart
		l.draft(0.1)
		local d2 = (cp(3).x - cp(2).x) ^ 2 + (cp(3).y - cp(2).y) ^ 2 + (cp(3).z - cp(2).z) ^ 2
		if d2 < S.DRAFT_REACH ^ 2 then
			t.expect(l.racer("b").draft == 0.1, "draft seconds")
			t.expect(l.racer("b").meter > S.RING_FILL, "DRAFT_FILL drips")
		end
		l.racer("a").pos = at(0.9) -- far away now
		l.draft(0.1)
		t.expect(l.racer("b").draft == 0, "draft resets off the slip")
	end)

	t.test("boost spends the cost and place follows RaceTrack.ahead", function()
		local l = RaceLoop.new(S, track)
		l.join("a")
		l.join("b")
		t.expect(l.boost("a", 0) == false, "no meter, no boost")
		l.pass("a", cp(1), 0)
		l.pass("a", cp(2), 0)
		l.pass("a", cp(3), 0)
		t.expect(l.boost("a", 0), "a spend")
		t.expect(math.abs(l.racer("a").meter - (3 * S.RING_FILL - S.BOOST.cost)) < 1e-9, "cost")
		t.expect(l.mult("a", 0.5) == S.BOOST.speed, "the burst multiplier")
		l.pass("b", cp(1), 0)
		t.expect(l.place("a") == 1 and l.place("b") == 2, "order by ahead")
		l.drop("a")
		t.expect(l.racer("a") == nil and l.place("b") == 1, "drop reorders")
	end)

	t.test("tied on the gate, place follows the bounded pos (#1902 R11)", function()
		local l = RaceLoop.new(S, track)
		l.join("a")
		l.join("b")
		l.pass("a", cp(1), 0)
		l.pass("b", cp(1), 0) -- both on gate 2
		l.racer("a").pos, l.racer("b").pos = S.ring(track, 2), cp(1)
		t.expect(l.place("a") == 1 and l.place("b") == 2, "nearer the gate ranks ahead")
		l.racer("b").pos = S.ring(track, 2) -- same spot, same gate: a real tie
		t.expect(l.place("a") == 1 and l.place("b") == 1, "a dead heat ties")
	end)

	t.test("a recorded on-course lap counts every gate, lap 2 starts (#1902 R14)", function()
		-- The server's own path: sample the spline at the track's speed in
		-- 0.1 s ticks, run each sample through the same `bound` cap the
		-- server's pos() applies, and pass it — every gate must count.
		local l = RaceLoop.new(S, track)
		local r = l.join("p")
		local len, speed, dt = S.length(track), S.speedOf(track), 0.1
		local u, last, seen = 0, nil, 0
		for _ = 1, math.ceil(len * 1.2 / (speed * dt)) do
			u += speed * dt / len
			local a = S.at(track, u)
			last = S.bound(last, a, speed * 2 * dt)
			if l.pass("p", last) then
				seen += 1
			end
			if r.run.lap == 2 then
				break
			end
		end
		t.expect(seen == S.CHECKPOINTS, "all 12 gates in order")
		t.expect(r.run.lap == 2 and r.run.next == 1, "lap 2 open at gate 1")
		t.expect(r.rings == S.CHECKPOINTS, "the card's ring count matches")
	end)
end
