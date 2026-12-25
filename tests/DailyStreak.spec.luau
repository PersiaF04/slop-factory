local DailyStreak = require("../packages/framework/src/DailyStreak")
local Economy = require("../packages/framework/src/Economy")

local config = { currency = "Coins", rewards = { 10, 20, 50 }, resetHourUtc = 0 }
local DAY, HOUR = 86400, 3600
local T0 = 1798761600 -- 2027-01-01 00:00 UTC

local function fresh()
	return Economy.new({ "Coins" }), { currencies = { Coins = 0 } }
end

return function(t)
	t.test("consecutive days extend the streak and the rewards cycle", function()
		local economy, data = fresh()
		local paid = {}
		for d = 0, 4 do
			t.expect(DailyStreak.claim(config, economy, "p", data, T0 + d * DAY + 5 * HOUR))
			table.insert(paid, economy:balance(data, "Coins"))
		end
		t.expect(data.daily.streak == 5)
		t.expect(table.concat(paid, ",") == "10,30,80,90,110", table.concat(paid, ","))
	end)

	t.test("a second claim on the same day pays nothing", function()
		local economy, data = fresh()
		t.expect(DailyStreak.claim(config, economy, "p", data, T0 + HOUR))
		local ok, reason = DailyStreak.claim(config, economy, "p", data, T0 + 23 * HOUR)
		t.expect(not ok and reason == "already claimed today")
		t.expect(economy:balance(data, "Coins") == 10)
	end)

	t.test("a missed day resets the streak to day 1", function()
		local economy, data = fresh()
		DailyStreak.claim(config, economy, "p", data, T0)
		DailyStreak.claim(config, economy, "p", data, T0 + DAY)
		t.expect(DailyStreak.claim(config, economy, "p", data, T0 + 3 * DAY))
		t.expect(data.daily.streak == 1 and economy:balance(data, "Coins") == 40)
	end)

	t.test("midnight UTC is the boundary whatever the player's time zone", function()
		local economy, data = fresh()
		-- 23:59 and 00:01 UTC are two days, though both are the same local evening in UTC-8.
		DailyStreak.claim(config, economy, "p", data, T0 - 60)
		t.expect(DailyStreak.claim(config, economy, "p", data, T0 + 60))
		t.expect(data.daily.streak == 2)
		-- 00:01 and 23:59 UTC are one day, though they straddle local midnight in UTC+9.
		t.expect(not DailyStreak.claim(config, economy, "p", data, T0 + DAY - 60))
	end)

	t.test("the reset hour moves the day boundary", function()
		local late = { currency = "Coins", rewards = { 10 }, resetHourUtc = 6 }
		t.expect(
			DailyStreak.dayIndex(late, T0 + 5 * HOUR) == DailyStreak.dayIndex(late, T0 - 12 * HOUR)
		)
		t.expect(
			DailyStreak.dayIndex(late, T0 + 6 * HOUR)
				== DailyStreak.dayIndex(late, T0 - 12 * HOUR) + 1
		)
	end)

	t.test("a clock that went backwards cannot pay twice", function()
		local economy, data = fresh()
		DailyStreak.claim(config, economy, "p", data, T0 + 2 * DAY)
		t.expect(not DailyStreak.claim(config, economy, "p", data, T0))
		t.expect(data.daily.streak == 1 and economy:balance(data, "Coins") == 10)
	end)
	t.test("with pause, a missed day carries the streak on instead of restarting it", function()
		local paused = table.clone(config)
		paused.pause = true
		local economy, data = fresh()
		DailyStreak.claim(paused, economy, "p", data, T0 + HOUR)
		DailyStreak.claim(paused, economy, "p", data, T0 + DAY + HOUR)
		t.expect(DailyStreak.next(paused, data, T0 + 5 * DAY) == 3)
		t.expect(DailyStreak.next(config, data, T0 + 5 * DAY) == 1, "off by default")
		t.expect(DailyStreak.next(paused, data, T0 + DAY + 2 * HOUR) == 0, "same day")
	end)
end
