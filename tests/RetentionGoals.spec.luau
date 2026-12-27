-- RetentionGoals (#1564): D1/D7 targets, 12 playtime gift rows, and live on-screen summaries.
local Config = require("../games/kite-rush/Config")
local RetentionGoals = require("../templates/simulator/src/shared/RetentionGoals")
local Rules = require("../templates/simulator/src/shared/Rules")

return function(t)
	t.test("targets, clock and rewardText cover every playtime gift kind", function()
		local tg = RetentionGoals.TARGETS
		t.expect(
			tg.d1 >= 0.13 and tg.d7 >= 0.03 and tg.sessionMinutes >= 12 and tg.sessionsPerDay >= 2
		)
		t.expect(RetentionGoals.clock(0) == "0:00" and RetentionGoals.clock(125) == "2:05")
		t.expect(RetentionGoals.clock(3661) == "1:01:01")
		local r = RetentionGoals.rewardText
		t.expect(r({ trains = 250 }, Rules.abbreviate) == "+250 trains")
		t.expect(r({ currency = "Gems", amount = 10 }, Rules.abbreviate) == "+10 Gems")
		t.expect(r({ boost = "breeze", minutes = 5 }, Rules.abbreviate) == "5m breeze x2")
		t.expect(r({ spin = 1 }, Rules.abbreviate) == "+1 spin")
		t.expect(r({ pet = "giftwrap_gecko" }, Rules.abbreviate) == "Exclusive!")
	end)

	t.test("giftRows tracks claimed, ready and locked slots over a session", function()
		local rows = RetentionGoals.giftRows(
			Config,
			{ started = 1000, claimed = { 1 } },
			1300,
			Rules.abbreviate
		)
		t.expect(#rows == 12 and rows[1].state == "claimed" and rows[2].state == "ready")
		t.expect(rows[3].state == "ready" and rows[4].state == "locked" and rows[4].left == 120)
	end)

	t.test("summary returns all four retention goals with ready counts and panels", function()
		local ready = RetentionGoals.summary(Config, {
			gifts = { started = 1000, claimed = { 1 } },
			spinLeft = 0,
			streak = { day = 3, ready = true },
			quests = { done = 1, total = 3, claimable = 2 },
		}, 1240)
		t.expect(#ready == 4 and ready[1].id == "gift" and ready[1].ready and ready[1].count == 1)
		t.expect(ready[2].id == "spin" and ready[2].ready and ready[2].panel == "daily")
		t.expect(
			ready[3].text == "Day 3 claim!" and ready[4].count == 2 and ready[4].panel == "quests"
		)
		local wait = RetentionGoals.summary(Config, {
			gifts = { started = 1000, claimed = {} },
			spinLeft = 90,
			streak = { day = 2, ready = false },
			quests = { done = 1, total = 3, claimable = 0 },
		}, 1030)
		t.expect(wait[1].text == "Gift 1:30" and wait[2].text == "Spin 1:30")
		t.expect(wait[3].text == "Day 2/7" and wait[4].text == "Quests 1/3")
	end)
end
