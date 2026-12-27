-- The hub leaderboards' pure rules (#1210): boards, scores, due writes, streaks and rows.
local HubBoards = require("../templates/simulator/src/shared/HubBoards")

local fmt = tostring

return function(t)
	t.test("three boards, each looked up by id; anything else is nil", function()
		t.expect(#HubBoards.BOARDS == 3 and HubBoards.board("topCombo").stat == "bestCombo")
		t.expect(HubBoards.board("nope") == nil and HubBoards.board(7) == nil)
		for _, board in HubBoards.BOARDS do
			t.expect(type(HubBoards.TEXT[board.id]) == "string", board.id)
		end
	end)
	t.test("scores read whole, non-negative save fields", function()
		local s = HubBoards.scores({ breezeEarned = 12.7, rebirths = 3, bestCombo = -4 })
		t.expect(s.topBreeze == 12 and s.topRebirths == 3 and s.topCombo == 0)
		t.expect(HubBoards.scores(nil).topBreeze == 0)
	end)
	t.test("only scores that grew past the last write are due", function()
		local scores = { topBreeze = 50, topRebirths = 2, topCombo = 9 }
		t.expect(#HubBoards.due(nil, { topBreeze = 0, topRebirths = 0, topCombo = 0 }) == 0)
		local due = HubBoards.due({ topBreeze = 50, topRebirths = 1, topCombo = 12 }, scores)
		t.expect(#due == 1 and due[1].id == "topRebirths" and due[1].score == 2)
		t.expect(#HubBoards.due(nil, scores) == 3, "never written: all due")
	end)
	t.test("Top Breeze counts gains of the training currency only", function()
		t.expect(HubBoards.earned({ currency = "Breeze", amount = 40.5 }, "Breeze") == 40)
		t.expect(HubBoards.earned({ currency = "Breeze", amount = -90 }, "Breeze") == 0)
		t.expect(HubBoards.earned({ currency = "Gems", amount = 5 }, "Breeze") == 0)
		t.expect(HubBoards.earned({ currency = "Breeze", amount = math.huge }, "Breeze") == 0)
		t.expect(HubBoards.earned(nil, "Breeze") == 0)
	end)
	t.test("a tap within the window extends the streak, a gap restarts it", function()
		local s = HubBoards.streak(nil, 10, 1.5)
		s = HubBoards.streak(s, 11, 1.5)
		s = HubBoards.streak(s, 12.5, 1.5)
		t.expect(s.count == 3 and s.at == 12.5)
		t.expect(HubBoards.streak(s, 14.1, 1.5).count == 1)
	end)
	t.test("ranks print; an unknown one is a dash", function()
		t.expect(HubBoards.rankText(4) == "#4" and HubBoards.rankText(0) == "-")
	end)
	t.test("rows: the page with names, then your own row off the page", function()
		local entries = {}
		for i = 1, 12 do
			entries[i] = { userId = i, score = 100 - i, rank = i }
		end
		local rows = HubBoards.rows(
			entries,
			{ ["1"] = "Ada" },
			{ userId = 2, score = 98, rank = 2 },
			fmt
		)
		t.expect(#rows == HubBoards.TOP, "capped, and you are on the page")
		t.expect(rows[1].name == "Ada" and rows[1].medal == "gold" and rows[1].score == "99")
		t.expect(rows[3].medal == "bronze")
		t.expect(rows[2].me and rows[2].name == "Flyer (You)" and rows[4].medal == nil)
		local off = HubBoards.rows(entries, nil, { userId = 99, score = 5, rank = 2 }, fmt)
		t.expect(#off == 11 and off[11].me and off[11].rank == 0 and off[11].medal == nil)
		local friends = HubBoards.rows({}, nil, { userId = 99, score = 5, rank = 2 }, fmt, true)
		t.expect(#friends == 1 and friends[1].rank == 2 and friends[1].medal == "silver")
		t.expect(#HubBoards.rows(nil, nil, { userId = 9, score = 0, rank = 0 }, fmt) == 0)
	end)
end
