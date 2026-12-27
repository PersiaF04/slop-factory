-- Kite skydiving scores (#1167): flare grades, the payout, board points and the short-lived
-- best-dive board, and the `dive:` checks the schema can't make.
local DiveScore = require("../templates/simulator/src/shared/DiveScore")

local SPEC = {
	from = "peak",
	height = 700,
	fall = { dive = 80, tuck = 140, glide = 14, steer = 55 },
	flare = { perfect = { 45, 75 }, good = { 25, 120 } },
	pay = { base = 10, ring = 5, miss = 0.25, mult = { perfect = 3, good = 2, late = 1 } },
	limit = 40,
	board = { size = 3, seconds = 600 },
}

return function(t)
	t.test("the flare's grade follows the height the server saw it at", function()
		t.expect(DiveScore.grade(SPEC, 60) == "perfect", "inside perfect")
		t.expect(DiveScore.grade(SPEC, 45) == "perfect" and DiveScore.grade(SPEC, 75) == "perfect")
		t.expect(DiveScore.grade(SPEC, 30) == "good" and DiveScore.grade(SPEC, 100) == "good")
		t.expect(DiveScore.grade(SPEC, 300) == "early", "far too high")
		t.expect(DiveScore.grade(SPEC, 10) == "late", "nearly down")
		t.expect(DiveScore.grade(SPEC, nil) == "late", "never flared")
		for _, grade in { "perfect", "good", "early", "late" } do
			t.expect(type(DiveScore.TEXT.grade[grade]) == "string", `{grade} has text`)
		end
	end)

	t.test("the payout: base plus rings, times the grade, cut off the pad", function()
		local gain = 4
		local perfect = { rings = 6, grade = "perfect", landed = true }
		t.expect(DiveScore.payout(SPEC, perfect, gain) == (10 + 30) * 3 * 4, "a perfect dive")
		local good = { rings = 2, grade = "good", landed = true }
		t.expect(DiveScore.payout(SPEC, good, gain) == (10 + 10) * 2 * 4, "a good one")
		local early = { rings = 0, grade = "early", landed = true }
		t.expect(DiveScore.payout(SPEC, early, gain) == 10 * 1 * 4, "early pays as late")
		local off = { rings = 6, grade = "perfect", landed = false }
		t.expect(DiveScore.payout(SPEC, off, gain) == (10 + 30) * 3 * 4 * 0.25, "off the pad")
	end)

	t.test("board points rank rings, then the flare, then the landing", function()
		t.expect(DiveScore.score({ rings = 6, grade = "perfect", landed = true }) == 1150)
		t.expect(DiveScore.score({ rings = 0, grade = "late", landed = false }) == 0)
		local a = DiveScore.score({ rings = 3, grade = "good", landed = true })
		local b = DiveScore.score({ rings = 3, grade = "late", landed = true })
		t.expect(a > b, "a better flare outranks")
	end)

	t.test("the board keeps each name's best, the top few, and forgets old dives", function()
		local board = {}
		board = DiveScore.rank(SPEC, board, { name = "ana", score = 500, at = 0 }, 0)
		board = DiveScore.rank(SPEC, board, { name = "bo", score = 900, at = 10 }, 10)
		board = DiveScore.rank(SPEC, board, { name = "ana", score = 300, at = 20 }, 20)
		t.expect(#board == 2 and board[1].name == "bo" and board[2].score == 500, "best kept")
		board = DiveScore.rank(SPEC, board, { name = "cy", score = 500, at = 30 }, 30)
		t.expect(board[2].name == "ana" and board[3].name == "cy", "a tie: earliest first")
		board = DiveScore.rank(SPEC, board, { name = "di", score = 100, at = 40 }, 40)
		t.expect(#board == 3 and board[3].name == "cy", "only the top `size`")
		board = DiveScore.rank(SPEC, board, nil, 605)
		t.expect(#board == 2 and board[1].name == "bo", "ana's dive at 0 aged out")
		board = DiveScore.rank(SPEC, board, nil, 700)
		t.expect(#board == 0, "a quiet server's board empties")
	end)

	t.test(
		"validate: a known zone, nested bands under the drop, ordered pay, time to land",
		function()
			t.expect(#DiveScore.validate(SPEC, { "meadow", "peak" }) == 0, "the fixture is valid")
			t.expect(#DiveScore.validate(SPEC, { "meadow" }) == 1, "unknown zone")
			local bad = table.clone(SPEC)
			bad.flare = { perfect = { 20, 75 }, good = { 25, 120 } }
			t.expect(string.find(DiveScore.validate(bad, { "peak" })[1], "inside good", 1, true))
			bad.flare, bad.height = SPEC.flare, 100
			t.expect(string.find(DiveScore.validate(bad, { "peak" })[1], "under height", 1, true))
			bad.height, bad.limit = 700, 10
			t.expect(string.find(DiveScore.validate(bad, { "peak" })[1], "limit", 1, true))
			bad.limit = 40
			bad.pay = { base = 1, ring = 1, miss = 0, mult = { perfect = 1, good = 2, late = 1 } }
			t.expect(string.find(DiveScore.validate(bad, { "peak" })[1], "pay.mult", 1, true))
		end
	)
end
