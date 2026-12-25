-- Rpg return hooks (#295): a daily XP streak that pays once a day and the hourly Emberfall.
local Config = require("../templates/rpg/src/shared/Config")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Hooks = require("../templates/rpg/src/shared/Hooks")
local Rules = require("../templates/rpg/src/shared/Rules")

local DAY = 86400

local function claim(data: any, now: number): number
	local wallet = Hooks.wallet(Config)
	DailyStreak.claim(Hooks.DAILY, wallet, nil, data, now)
	return wallet.paid
end

return function(t)
	t.test("daily XP pays once a day and escalates to a whole level", function()
		local data = Rules.defaults()
		data.class = "warden"
		local now = 1000 * DAY + 3600
		t.expect(claim(data, now) == 12, "day 1: 25% of 50 XP")
		t.expect(claim(data, now + 60) == 0, "a second claim the same day pays nothing")
		t.expect(Hooks.dailyText(0, 1) == "Come back tomorrow: day 2 pays 25% of a level")
		for day = 2, 6 do
			t.expect(claim(data, now + (day - 1) * DAY) > 0, `day {day}`)
		end
		local toNext = Rules.xpToNext(Config, data.level)
		local paid = claim(data, now + 6 * DAY)
		t.expect(paid == toNext and data.daily.streak == 7, "day 7: a level")
		t.expect(Hooks.dailyText(paid, 7) == `Day 7 streak: +{paid} XP`)
	end)

	t.test("Emberfall runs the first ten minutes of each hour and boosts kill XP", function()
		t.expect(Hooks.killXp(30, 7200 + 60) == 45 and Hooks.killXp(30, 7200 + 600) == 30)
		t.expect(Hooks.eventText(7200 + 59) == "Emberfall! Kills pay x1.5 XP for 9:01")
		t.expect(Hooks.eventText(7200 + 1800) == "Next Emberfall in 30 min")
	end)

	t.test("the join panel: rested XP banked and the calendar with today's claim", function()
		local Hud = require("../templates/rpg/src/shared/Hud")
		local SessionHooks = require("../packages/framework/src/SessionHooks")
		t.expect(Hud.welcome(30) == "Welcome back! +30 rested XP: kills pay double")
		t.expect(Hud.welcome(0) == "Daily XP streak")
		local data = Rules.defaults()
		local cells = SessionHooks.calendar(Hooks.DAILY, data, 1000 * DAY)
		t.expect(#cells == 7 and cells[1].state == "today" and cells[2].state == "next")
		t.expect(Hud.cell(cells[1]) == "Day 1\n25%" and Hud.cell(cells[7]) == "Day 7\n100%")
	end)

	t.test("the session summary: gains and the levels to the longer goal", function()
		local Hud = require("../templates/rpg/src/shared/Hud")
		local SessionHooks = require("../packages/framework/src/SessionHooks")
		local data = Rules.defaults()
		data.class = "warden"
		local goals = Rules.goals(Config, data)
		local lines = SessionHooks.summary({ XP = 120 }, Hud.milestone(goals))
		t.expect(lines[1] == "+120 XP" and lines[2] == "2 to Hollow Keep (Lv 3)")
		data.level = 3
		t.expect(Hud.milestone(Rules.goals(Config, data)).name == "Lv 30")
		t.expect(Hud.milestone({}) == nil)
	end)
end
