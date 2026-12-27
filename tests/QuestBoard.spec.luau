-- QuestBoard (#1180): the hub notice board's notes, reward icons, claim stamps and timer.
local QuestBoard = require("../templates/simulator/src/shared/QuestBoard")

local function slate()
	return {
		picks = {
			{ id = "a", kind = "train", goal = 10, reward = { currency = "Gems", amount = 5 } },
			{ id = "b", kind = "earn", goal = 4, reward = { currency = "Breeze", amount = 9 } },
			{ id = "c", kind = "hatch", goal = 2, reward = { boost = "luck", minutes = 10 } },
		},
		progress = { a = 3.7, b = 9 },
		claimed = { c = true },
	}
end

return function(t)
	t.test("notes keep slate order with capped, whole progress", function()
		local notes = QuestBoard.notes(QuestBoard.rows(slate()))
		t.expect(notes[1].id == "a" and notes[2].id == "b" and notes[3].id == "c")
		t.expect(notes[1].state == "open" and notes[1].got == 3 and notes[1].fraction == 0.3)
		t.expect(notes[2].state == "ready" and notes[2].got == 4, "over-goal progress caps")
		t.expect(notes[3].state == "claimed" and notes[3].fraction == 1, "claimed reads full")
	end)

	t.test("reward icons: gems cut, other currencies coin, boosts arrow", function()
		local notes = QuestBoard.notes(QuestBoard.rows(slate()))
		t.expect(notes[1].icon == "gem" and notes[2].icon == "coin" and notes[3].icon == "boost")
		t.expect(QuestBoard.icon(nil) == "coin" and QuestBoard.icon({ hatch = 1 }) == "coin")
		for _, n in notes do
			t.expect(table.find(QuestBoard.ICONS, n.icon) ~= nil)
		end
	end)

	t.test("a tapped ready note waits as pending; open and claimed ignore it", function()
		local notes = QuestBoard.notes(QuestBoard.rows(slate()), { a = true, b = true, c = true })
		t.expect(notes[1].state == "open" and notes[2].state == "pending")
		t.expect(notes[3].state == "claimed")
		t.expect(QuestBoard.claimable(notes) == 0, "a tap drops the badge while it waits")
		t.expect(QuestBoard.claimable(QuestBoard.notes(QuestBoard.rows(slate()))) == 1)
	end)

	t.test("bad slates, rows and NaN progress draw nothing wrong", function()
		t.expect(#QuestBoard.rows(nil) == 0 and #QuestBoard.rows({}) == 0)
		t.expect(#QuestBoard.notes("bad") == 0)
		local n = QuestBoard.notes({ { id = "x", kind = "k", goal = 0, got = 0 / 0 } })[1]
		t.expect(n.got == 0 and n.goal == 1 and n.fraction == 0 and n.state == "open")
	end)

	t.test("event rows read as notes and keep their own text", function()
		local rows = {
			{ id = "x", text = "Glide", kind = "glideChunk", goal = 1, got = 1, done = true },
			{ id = "y", text = "Win", kind = "raidWin", goal = 4, got = 1, claimed = false },
		}
		local notes = QuestBoard.notes(rows, { x = true })
		t.expect(notes[1].state == "pending" and notes[1].text == "Glide")
		t.expect(notes[2].state == "open" and notes[2].fraction == 0.25)
		t.expect(rows[1].state == nil, "the synced rows are never mutated")
	end)

	t.test("only a server-confirmed claim stamps, and only once", function()
		local s = slate()
		local before = QuestBoard.notes(QuestBoard.rows(s), { b = true })
		s.claimed.b = true
		local after = QuestBoard.notes(QuestBoard.rows(s))
		local ids = QuestBoard.stamped(before, after)
		t.expect(#ids == 1 and ids[1] == "b", "c was already claimed")
		t.expect(#QuestBoard.stamped(after, after) == 0)
		t.expect(#QuestBoard.stamped({}, after) == 0, "the first sync after joining never stamps")
	end)

	t.test("the refresh clock reads days, hours or minutes", function()
		t.expect(QuestBoard.clock(2 * 86400 + 4 * 3600 + 59) == "2d 04h")
		t.expect(QuestBoard.clock(4 * 3600 + 12 * 60 + 30) == "4h 12m")
		t.expect(QuestBoard.clock(725) == "12:05" and QuestBoard.clock(-5) == "0:00")
	end)

	t.test("claimedIn names the span and how deep into it the player is", function()
		local quests = { daily = slate(), weekly = { claimed = { w = true, v = true } } }
		local span, count = QuestBoard.claimedIn(quests, "c")
		t.expect(span == "daily" and count == 1)
		span, count = QuestBoard.claimedIn(quests, "w")
		t.expect(span == "weekly" and count == 2)
		t.expect(QuestBoard.claimedIn(quests, "x") == nil and QuestBoard.claimedIn(nil, "c") == nil)
	end)
end
