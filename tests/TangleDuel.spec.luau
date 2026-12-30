-- Tangle duel rules (#852 lane G): who tangles, the swinging marker, server-judged taps and
-- the winner's Breeze bonus.
local TangleDuel = require("../templates/simulator/src/shared/TangleDuel")

local SPEC = { reach = 6, period = 1, window = 3, cooldown = 30, bonus = 5 }

return function(t)
	t.test("validate wants a full swing in the window and one duel at a time", function()
		t.expect(#TangleDuel.validate(SPEC) == 0, "the fixture is valid")
		local short = table.clone(SPEC)
		short.window, short.cooldown = 0.5, 0.2
		local errors = TangleDuel.validate(short)
		t.expect(#errors == 2, table.concat(errors, "; "))
		t.expect(string.find(errors[1], "window: must be at least period", 1, true) ~= nil)
		t.expect(string.find(errors[2], "cooldown: must be at least window", 1, true) ~= nil)
	end)

	t.test("two kites tangle within reach, then not again until the cooldown passes", function()
		local last = {}
		t.expect(select(2, TangleDuel.tangles(SPEC, 1, 1, 0, 0, last)) == "can't tangle itself")
		t.expect(select(2, TangleDuel.tangles(SPEC, 1, 2, 6.1, 0, last)) == "too far apart")
		t.expect(TangleDuel.tangles(SPEC, 1, 2, 6, 0, last) == true, "on the edge of reach")
		local duel = TangleDuel.start(1, 2, 10, last)
		t.expect(duel.a == 1 and duel.start == 10 and last[1] == 10 and last[2] == 10)
		t.expect(select(2, TangleDuel.tangles(SPEC, 2, 3, 0, 39.9, last)) == "still untangling")
		t.expect(TangleDuel.tangles(SPEC, 3, 2, 0, 40, last) == true, "free again after 30 s")
	end)

	t.test("the marker swings edge to edge and back once a period; centre scores 1", function()
		t.expect(TangleDuel.marker(SPEC, 0) == 0 and TangleDuel.marker(SPEC, 0.5) == 1)
		t.expect(TangleDuel.marker(SPEC, 0.25) == 0.5 and TangleDuel.marker(SPEC, 0.75) == 0.5)
		t.expect(TangleDuel.marker(SPEC, 1) == 0, "back at the start")
		t.expect(TangleDuel.score(SPEC, 0.25) == 1 and TangleDuel.score(SPEC, 1.75) == 1, "centre")
		t.expect(TangleDuel.score(SPEC, 0) == 0 and TangleDuel.score(SPEC, 0.5) == 0, "edges")
		t.expect(math.abs(TangleDuel.score(SPEC, 0.125) - 0.5) < 1e-9, "halfway")
	end)

	t.test("the guided timing is slower without mutating the duel spec", function()
		local e = TangleDuel.guided(SPEC)
		t.expect(e.period == 2.5 and SPEC.period == 1 and TangleDuel.score(e, 0.625) == 1, "slower")
	end)
	t.test("taps count once per player, only for the two players, only in the window", function()
		local duel = TangleDuel.start(1, 2, 100, {})
		t.expect(select(2, TangleDuel.tap(SPEC, duel, 3, 100.25)) == "not in this duel")
		t.expect(select(2, TangleDuel.tap(SPEC, duel, 1, 99)) == "the duel is closed", "before")
		t.expect(select(2, TangleDuel.tap(SPEC, duel, 1, 103.1)) == "the duel is closed", "after")
		t.expect(TangleDuel.tap(SPEC, duel, 1, 100.25) == true and duel.taps[1] == 1)
		t.expect(select(2, TangleDuel.tap(SPEC, duel, 1, 101.25)) == "already tapped")
		t.expect(not TangleDuel.over(SPEC, duel, 101), "open while one player still can tap")
		t.expect(TangleDuel.over(SPEC, duel, 103.1), "over when the window closes")
		t.expect(TangleDuel.tap(SPEC, duel, 2, 100.5) and TangleDuel.over(SPEC, duel, 100.5))
	end)

	t.test("the nearer tap wins bonus Trains, a lone tap wins, a tie pays nothing", function()
		local function duel(taps)
			return { a = 1, b = 2, start = 0, taps = taps }
		end
		local winner, breeze = TangleDuel.settle(SPEC, duel({ [1] = 0.4, [2] = 0.9 }), 7)
		t.expect(winner == 2 and breeze == 35, "5 Trains at a gain of 7")
		t.expect(TangleDuel.settle(SPEC, duel({ [1] = 0 }), 7) == 1, "the only tap wins")
		winner, breeze = TangleDuel.settle(SPEC, duel({ [1] = 0.5, [2] = 0.5 }), 7)
		t.expect(winner == nil and breeze == 0, "a tie has no winner")
		winner, breeze = TangleDuel.settle(SPEC, duel({}), 7)
		t.expect(winner == nil and breeze == 0, "no taps, no winner")
	end)
end
