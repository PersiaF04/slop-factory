-- WelcomeBack (#1187): the welcome-back card's pure rules — the away time that pays, its
-- duration text, the doubling pass, the server's hold and payout, and the count-up.
local WelcomeBack = require("../templates/simulator/src/shared/WelcomeBack")

local OFFLINE = { cap = 8 * 3600, min = 60 }

return function(t)
	t.test("away seconds match Rules.offline: capped, nothing new, short or backwards", function()
		t.expect(WelcomeBack.awaySeconds(1000, 1000 + 7200, OFFLINE) == 7200)
		t.expect(WelcomeBack.awaySeconds(1000, 1000 + 99 * 3600, OFFLINE) == OFFLINE.cap)
		t.expect(WelcomeBack.awaySeconds(0, 50000, OFFLINE) == 0, "a new save")
		t.expect(WelcomeBack.awaySeconds(1000, 1030, OFFLINE) == 0, "under the minimum")
		t.expect(WelcomeBack.awaySeconds(5000, 1000, OFFLINE) == 0, "a clock gone back")
	end)

	t.test("durations read in hours and minutes", function()
		t.expect(WelcomeBack.duration(30) == "a moment")
		t.expect(WelcomeBack.duration(14 * 60 + 59) == "14m")
		t.expect(WelcomeBack.duration(2 * 3600 + 5 * 60) == "2h 05m")
		t.expect(WelcomeBack.duration(8 * 3600) == "8h 00m")
	end)

	t.test("the doubling pass is the existing bonus-1 pass, never a pending one", function()
		local config = {
			monetization = {
				passes = {
					{ id = 0, name = "Soon", perk = { bonus = 1 } },
					{ id = 7, name = "Auto Train", perk = { autoTrain = true } },
					{ id = 9, name = "Double Breeze", perk = { bonus = 1 } },
					{ id = 11, name = "Triple Breeze", perk = { bonus = 2 } },
				},
			},
		}
		local id, name = WelcomeBack.doublePass(config)
		t.expect(id == 9 and name == "Double Breeze", tostring(name))
		t.expect(WelcomeBack.doublePass({}) == nil, "a game without passes offers no x2")
	end)

	t.test("the hold pays once: x2 when offered and owned, due after the wait", function()
		t.expect(WelcomeBack.hold(0, 600, true, 0) == nil, "nothing to pay, no card")
		local held = WelcomeBack.hold(500, 3600, true, 100) :: any
		t.expect(WelcomeBack.payout(held, true) == 1000)
		t.expect(WelcomeBack.payout(held, false) == 500, "the pass was lost meanwhile")
		local plain = WelcomeBack.hold(500, 3600, false, 100) :: any
		t.expect(WelcomeBack.payout(plain, true) == 500, "not offered, never doubled")
		t.expect(not WelcomeBack.due(held, 100 + WelcomeBack.AUTO_CLAIM - 1))
		t.expect(WelcomeBack.due(held, 100 + WelcomeBack.AUTO_CLAIM))
	end)

	t.test("the count-up eases out in whole numbers and lands exactly", function()
		local a, b = WelcomeBack.countUp(0, 1000, 0.2, 1), WelcomeBack.countUp(0, 1000, 0.6, 1)
		t.expect(a > 200 and b > a and b < 1000, `{a} {b}`)
		t.expect(a == math.floor(a))
		t.expect(WelcomeBack.countUp(0, 1000, 1, 1) == 1000)
		t.expect(WelcomeBack.countUp(500, 1000, 0, 0) == 1000, "reduced motion snaps")
		t.expect(WelcomeBack.countUp(500, 1000, 0, 0.5) == 500)
	end)

	t.test("the plan: one Claim, or x2 with the stamp and the pass's caption", function()
		local p = WelcomeBack.plan(400, 3 * 3600, false, "Double Breeze")
		t.expect(p.away == "Away for 3h 00m" and p.total == 400 and p.button == "Claim")
		t.expect(p.stamp == nil and p.caption == nil)
		local d = WelcomeBack.plan(400, 120, true, "Double Breeze")
		t.expect(d.amount == 400 and d.total == 800 and d.button == "Claim x2")
		t.expect(d.stamp == "x2" and d.caption == "Double Breeze doubles it", d.caption)
	end)
end
