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

	t.test("the board: each name's best recent dive, the top few, cut dives rise", function()
		local dives, now = {}, 0
		local function dive(name, score)
			now += 10
			dives = DiveScore.recent(SPEC, dives, { name = name, score = score, at = now }, now)
		end
		dive("ana", 500)
		dive("bo", 900)
		dive("ana", 300)
		local board = DiveScore.top(SPEC, dives)
		t.expect(#board == 2 and board[1].name == "bo" and board[2].score == 500, "best kept")
		dive("cy", 500)
		dive("di", 100)
		board = DiveScore.top(SPEC, dives)
		t.expect(board[2].name == "ana" and board[3].name == "cy", "a tie: earliest first")
		t.expect(#board == 3, "only the top `size`")
		dives = DiveScore.recent(SPEC, dives, nil, 615)
		board = DiveScore.top(SPEC, dives)
		t.expect(board[1].name == "bo" and board[2].name == "cy", "ana's 500 aged out")
		t.expect(board[3].name == "ana" and board[3].score == 300, "her later 300 rises")
		t.expect(#DiveScore.top(SPEC, DiveScore.recent(SPEC, dives, nil, 700)) == 0, "it empties")
		t.expect(DiveScore.payout(SPEC, { rings = 1, grade = "late", landed = false }, 1) == 4)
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
