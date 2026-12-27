local Playtest = require("../packages/framework/src/Playtest")

-- A fake bot: rewards at `reward`, wows at `wow`, buys at `buy` (default: with the reward),
-- goal `next` seconds away (nil: no goal).
local function fake(reward: number, wow: number?, next: number?, buy: number?)
	return {
		step = function(_, now)
			return {
				if now >= reward then "reward" else "",
				if wow and now >= wow then "wow" else "",
				if now >= (buy or reward) then "purchase" else "",
			}
		end,
		goals = function()
			return { next = next, long = "Rebirth" }
		end,
	}
end

return function(t)
	t.test("records first reward, first wow and blind seconds on a virtual clock", function()
		local m = Playtest.run(fake(2, 90, 30), 300, 1)
		t.expect(m.firstReward == 2 and m.firstWow == 90 and m.blindSeconds == 0)
		t.expect(#Playtest.check(m) == 0, "inside the bar")
		local slow = Playtest.check(Playtest.run(fake(31, nil, 121), 200, 0.5))
		t.expect(slow[1] == "first reward at 31 s (bar 30 s)", slow[1])
		t.expect(slow[2] == "first purchase or upgrade at 31 s (bar 30 s)", slow[2])
		t.expect(slow[3] == "first wow never (bar 180 s)", slow[3])
		t.expect(slow[4] == "no next goal within 120 s for 200 s", slow[4])
		t.expect(Playtest.run(fake(1, 1, nil), 10, 1).blindSeconds == 10, "no goal is blind")
		t.expect(m.fails == 0, "no funny fails from a bot that never fails")
		local clumsy = fake(1, 1, 10)
		clumsy.step = function(_, now)
			return if now % 3 == 0 then { "reward", "funny" } else { "reward", "wow" }
		end
		t.expect(Playtest.run(clumsy, 9, 1).fails == 3, "every funny fail counts")
	end)

	t.test("a first purchase or upgrade over 30 s fails, and never buying fails too", function()
		local m = Playtest.run(fake(3, 60, 30, 30), 120, 1)
		t.expect(m.firstPurchase == 30 and #Playtest.check(m) == 0, "a buy at 30 s is in the bar")
		local late = Playtest.run(fake(12, 60, 30, 31), 120, 1)
		local failures = Playtest.check(late)
		t.expect(#failures == 1 and failures[1] == "first purchase or upgrade at 31 s (bar 30 s)")
		local never = Playtest.run(fake(1, 1, 10, math.huge), 60, 1)
		t.expect(Playtest.check(never)[1] == "first purchase or upgrade never (bar 30 s)")
		t.expect(Playtest.BAR.firstPurchase == 30, "R01b's researched bar")
	end)

	t.test("R01 is its own measured line against 10 s, met or over", function()
		local fast = Playtest.run(fake(3, 60, 30), 60, 1)
		t.expect(
			Playtest.r01(fast) == "R01 first reward at 3 s (bar 10 s): met",
			Playtest.r01(fast)
		)
		local slow = Playtest.run(fake(12, 60, 30), 60, 1)
		t.expect(Playtest.r01(slow) == "R01 first reward at 12 s (bar 10 s): over")
		t.expect(#Playtest.check(slow) == 0, "measured, not a failure of the 30 s bar")
		local never = Playtest.run(fake(math.huge, 60, 30), 60, 1)
		t.expect(Playtest.r01(never) == "R01 first reward never (bar 10 s): over")
		t.expect(Playtest.R01 == 10, "the researched R01 bar")
	end)

	t.test("a missing longer goal is blind too, and the bar is the #295 bar", function()
		local bot = fake(1, 1, 10)
		bot.goals = function()
			return { next = 10 }
		end
		t.expect(Playtest.run(bot, 5, 1).blindSeconds == 5, "no long goal")
		local bar = Playtest.BAR
		t.expect(bar.firstReward == 30 and bar.firstWow == 180 and bar.nextGoal == 120)
	end)

	t.test(
		"onboarding bars check first reward (10 s), hatch (60 s), zone (300 s) and return skip",
		function()
			local bot = {
				step = function(_, now)
					local out = {}
					if now >= 2 then
						table.insert(out, "reward")
					end
					if now >= 15 then
						table.insert(out, "hatch")
					end
					if now >= 240 then
						table.insert(out, "zone")
					end
					return out
				end,
				goals = function()
					return { next = 10, long = "Windy Cliffs" }
				end,
			}
			local m = Playtest.run(bot, 300, 1)
			t.expect(m.firstReward == 2 and m.firstHatch == 15 and m.firstZone == 240)
			t.expect(#Playtest.checkOnboarding(m, true) == 0, "all four onboarding bars met")
			local bad = Playtest.checkOnboarding(
				{ firstReward = 11, firstHatch = 61, firstZone = 301, blindSeconds = 0, fails = 0 },
				false
			)
			t.expect(bad[1] == "first reward at 11 s (bar 10 s)", bad[1])
			t.expect(bad[2] == "first hatch at 61 s (bar 60 s)", bad[2])
			t.expect(bad[3] == "first zone at 301 s (bar 300 s)", bad[3])
			t.expect(bad[4] == "tour not skipped on return", bad[4])
		end
	)
end
