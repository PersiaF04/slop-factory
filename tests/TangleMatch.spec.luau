-- Tangle Duels rebuilt (#1756 T1): opt-in invites, best of 3, rank.
local M = require("../templates/simulator/src/shared/TangleMatch")

return function(t)
	t.test("a duel starts only when the invited player accepts", function()
		local inv, snooze = {}, {}
		t.expect(not M.invite(inv, snooze, 1, 1, 0), "not yourself")
		t.expect(
			M.invite(inv, snooze, 1, 2, 0) and not M.invite(inv, snooze, 3, 2, 1),
			"one invite at a time"
		)
		t.expect(M.answer(inv, snooze, 2, 1, false, 2) == nil, "declined")
		t.expect(not M.invite(inv, snooze, 1, 2, 10), "a declined pair snoozes")
		t.expect(M.invite(inv, snooze, 1, 2, 40), "and can ask again later")
		t.expect(M.answer(inv, snooze, 2, 1, true, 40 + M.INVITE_TTL) == nil, "a stale yes")
		M.invite(inv, snooze, 1, 2, 60)
		local m = M.answer(inv, snooze, 2, 1, true, 61)
		t.expect(m and m.a == 1 and m.b == 2 and m.round == 1, "accepted: round 1")
	end)

	t.test("rounds get faster, narrower and wobblier; taps judge by the zone", function()
		t.expect(
			M.ROUND[3].period < M.ROUND[1].period and M.ROUND[3].zone < M.ROUND[1].zone,
			"harder"
		)
		t.expect(
			M.marker(1, 0, 0) == 0 and math.abs(M.marker(1, M.ROUND[1].period / 4, 0) - 1) < 1e-9,
			"sweeps"
		)
		t.expect(M.marker(2, 0.2, 0) ~= M.marker(2, 0.2, 1), "the wobble's phase is seeded")
		t.expect(
			M.judge(1, 0.02).kind == "perfect" and M.judge(1, -0.15).kind == "hit",
			"core, zone"
		)
		t.expect(M.judge(3, 0.15).kind == "miss", "round 3's zone is narrower")
	end)

	t.test(
		"the better tap wins the round, a perfect stuns, two misses replay, 2 wins take it",
		function()
			local m = { a = 1, b = 2, round = 1, wins = { [1] = 0, [2] = 0 }, stun = {} }
			t.expect(
				M.round(m, M.judge(1, 0.01), M.judge(1, 0.1)) == 1 and m.stun[2],
				"perfect beats hit, stuns"
			)
			t.expect(M.round(m, nil, nil) == nil and m.round == 2, "two misses replay the round")
			t.expect(M.round(m, M.judge(2, 0.1), M.judge(2, 0.05)) == 2, "closer hit wins")
			t.expect(M.winner(m) == nil, "1-1")
			M.round(m, M.judge(3, 0.01), nil)
			t.expect(M.winner(m) == 1 and m.wins[1] == 2, "2 wins take the match")
		end
	)

	t.test("rank: upsets pay more, tiers by rating", function()
		t.expect(M.delta(1000, 1000, true) == 16 and M.delta(1000, 1000, false) == -16, "even")
		t.expect(
			M.delta(1000, 1300, true) > 16 and M.delta(1300, 1000, true) < 16,
			"upsets pay more"
		)
		t.expect(
			M.tier(M.RATING) == "Paper" and M.tier(1150) == "Silk" and M.tier(1400) == "Storm",
			"tiers"
		)
	end)
end
