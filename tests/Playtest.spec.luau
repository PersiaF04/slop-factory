local Playtest = require("../packages/framework/src/Playtest")

-- A fake bot: rewards at `reward`, wows at `wow`, goal `next` seconds away (nil: no goal).
local function fake(reward: number, wow: number?, next: number?)
	return {
		step = function(_, now)
			return {
				if now >= reward then "reward" else "",
				if wow and now >= wow then "wow" else "",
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
		t.expect(slow[2] == "first wow never (bar 180 s)", slow[2])
		t.expect(slow[3] == "no next goal within 120 s for 200 s", slow[3])
		t.expect(Playtest.run(fake(1, 1, nil), 10, 1).blindSeconds == 10, "no goal is blind")
	end)

	t.test("records the first funny fail and never fails the bar without one", function()
		local seen = 0
		local bot = {
			step = function(_, now)
				seen += 1
				return if now == 7 or now == 9 then { "funny" } else { "reward", "wow" }
			end,
			goals = function()
				return { next = 1, long = "Rebirth" }
			end,
		}
		local m = Playtest.run(bot, 20, 1)
		t.expect(seen == 20 and m.firstFunny == 7, "first funny fail at 7 s")
		t.expect(Playtest.run(fake(1, 1, 1), 10, 1).firstFunny == nil, "no funny fail seen")
		t.expect(
			#Playtest.check(Playtest.run(fake(1, 1, 1), 10, 1)) == 0,
			"funny is not a bar item"
		)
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
end
