-- Starfall Catch rounds (#1756 S2): rounds run through the hub; claims are checked server-side.
local Starfall = require("../templates/simulator/src/shared/Starfall")
local StarfallRound = require("../templates/simulator/src/server/StarfallRound")

return function(t)
	t.test("a claimed catch counts only where and when the drop is falling", function()
		local phases, finished, registered, events = {}, nil, nil, {}
		local pos = { 0, 0, 0 }
		local hub = {
			begin = function()
				return true
			end,
			phase = function(_, _, phase, extra)
				table.insert(phases, { phase, extra })
			end,
			finish = function(_, _, run)
				finished = run
			end,
			register = function(_, spec)
				registered = spec
			end,
		}
		local round = StarfallRound.new({
			Starfall = Starfall,
			hub = hub,
			where = function()
				return pos
			end,
			touch = function()
				return false
			end,
			currency = "Breeze",
			seed = function()
				return 42
			end,
			advance = function(_, event)
				table.insert(events, event)
				return event ~= "finish" or events[#events - 1] == "streak"
			end,
		})
		local p = {}
		t.expect(
			registered and registered.stars == Starfall.STARS,
			"registers its stars with the hub"
		)
		t.expect(registered.card == true, "shared result card")
		t.expect(round.start(p, 100), "starts")
		t.expect(phases[1][1] == "intro" and phases[1][2].seed == 42, "the seed rides the intro")
		local t0 = 100 + StarfallRound.COUNTDOWN
		local drops = Starfall.round(42)
		local i = 1
		while drops[i].kind ~= "star" do
			i += 1
		end
		local d = drops[i]
		local now = t0 + d.at + Starfall.FALL / 2 -- halfway down
		t.expect(not round.claim(p, i, now), "nothing counts before play")
		round.tick(t0)
		t.expect(phases[#phases][1] == "play", "play opens after the countdown")
		local q = StarfallRound.at(Starfall, d, t0, now) :: { number }
		pos = { q[1] + 20, q[2], q[3] }
		t.expect(not round.claim(p, i, now), "too far away")
		pos = q
		t.expect(not round.claim(p, i, t0 + d.at - 1), "not falling yet")
		pos = { q[1], q[2] - 4 - 3 - 2, q[3] } -- a claim made a little early, on a skewed clock
		t.expect(round.claim(p, i, now), "caught with the clock's slack")
		t.expect(not round.claim(p, i, now), "a drop counts once")
		round.tick(now)
		local hud = phases[#phases][2].hud
		t.expect(hud.caught == 1 and hud.score == 1 and hud.left > 0, "the HUD hears the catch")
		round.tick(t0 + Starfall.ROUND)
		t.expect(
			finished.score == 1 and finished.rewards[1].amount == StarfallRound.PAY,
			"ends, pays"
		)
		t.expect(finished.metrics.score == 1, "the Atlas goal counts stars caught")
		t.expect(round.start(p, 200, true), "the guided round starts")
		local gt0, guide = 200 + StarfallRound.COUNTDOWN, Starfall.guided(42)
		round.tick(gt0 + Starfall.GUIDED.round)
		registered.again(p)
		t.expect(phases[#phases][2].guided == true, "an unfinished tutorial retries guided")
		round.leave(p)
		round.start(p, 300, true)
		gt0 = 300 + StarfallRound.COUNTDOWN
		round.tick(gt0)
		for gi = 1, 3 do
			local gd = guide[gi]
			local at = gt0 + gd.at + Starfall.FALL / 2
			pos = StarfallRound.at(Starfall, gd, gt0, at)
			t.expect(round.claim(p, gi, at), `guided catch {gi}`)
		end
		t.expect(events[2] == "catch" and events[#events] == "streak", "the coach sees the streak")
		round.tick(gt0 + Starfall.GUIDED.round)
		t.expect(events[#events] == "finish" and finished.score == 3, "the guided round finishes")
		registered.again(p)
		t.expect(phases[#phases][2].guided == false, "a finished tutorial can move on")
		local level = StarfallRound.new({ -- a Sky Atlas level's round (#1756 E3)
			Starfall = Starfall,
			hub = hub,
			atlas = function()
				return { seed = 777, difficulty = 6 }
			end,
		} :: any)
		level.start({}, 0)
		t.expect(phases[#phases][2].seed == 777 and phases[#phases][2].difficulty == 6, "drawn")
	end)
end
