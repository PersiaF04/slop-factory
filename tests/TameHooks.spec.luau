local Collectibles = require("../packages/framework/src/Collectibles")
local Config = require("../templates/tame/src/shared/Config")
local DailyStreak = require("../packages/framework/src/DailyStreak")
local Hooks = require("../templates/tame/src/shared/Hooks")
local LiveEvents = require("../packages/framework/src/LiveEvents")
local LiveOps = require("../packages/framework/src/LiveOps")
local Rules = require("../templates/tame/src/shared/Rules")

local DAY, T0 = 86400, 1767225600 -- 2026-01-01 00:00 UTC

return function(t)
	t.test("the daily streak pays lures once a UTC day and resets after a miss", function()
		local data = Rules.defaults()
		local claim = function(now)
			return DailyStreak.claim(Hooks.DAILY, Hooks.WALLET, nil, data, now)
		end
		t.expect(claim(T0 + 3600) and data.lures == 1 and data.daily.streak == 1)
		t.expect(not claim(T0 + 20 * 3600) and data.lures == 1, "twice in one day")
		t.expect(claim(T0 + DAY) and claim(T0 + 2 * DAY) and data.lures == 4)
		t.expect(claim(T0 + 5 * DAY) and data.daily.streak == 1 and data.lures == 5)
		t.expect(Hooks.dailyText(2, 3) == "Day 3 streak: +2 lures")
		t.expect(Hooks.dailyText(0, 3) == Hooks.TEXT.tomorrow)
	end)

	t.test("live ops pays the lure streak from a generated game's liveops block", function()
		local data, clock = Rules.defaults(), T0 + 3600
		local live = LiveOps.new({
			config = Hooks.liveops(Config.liveops),
			saves = {
				get = function()
					return data
				end,
			},
			economy = Hooks.WALLET,
			multipliers = {},
			store = {
				GetAsync = function()
					return nil
				end,
			},
			clock = function()
				return clock
			end,
		})
		t.expect(live.view(nil).ready and live.view(nil).reward == 1, "an old save claims day 1")
		t.expect(live.claim(nil) and data.lures == 1 and data.daily.streak == 1)
		t.expect(not live.claim(nil) and data.lures == 1, "once a day")
		clock += 2 * DAY
		t.expect(live.claim(nil) and data.daily.streak == 1 and data.lures == 2, "a miss resets")
	end)

	t.test("the Glimmer Surge runs the first 10 minutes of every hour", function()
		local on, left = Hooks.surge(T0 + 60)
		t.expect(on and left == 540)
		on, left = Hooks.surge(T0 + 600)
		t.expect(not on and left == 3000)
		t.expect(Hooks.surgeText(T0 + 60.4) == "Glimmer Surge! Rare creatures for 9:00")
		t.expect(Hooks.surgeText(T0 + 1800) == "Next Glimmer Surge in 30 min")
	end)

	t.test("during the Surge rarer creatures spawn about 3x as often", function()
		local spec = Rules.zoneSpec(Config, "ridge")
		t.expect(Hooks.surgeSpec(spec, false) == spec, "no change outside the Surge")
		local surge = Collectibles.new(Hooks.surgeSpec(spec, true))
		t.expect(surge.totalWeight == 70 + 25 * 3 + 5 * 3, `{surge.totalWeight}`)
		t.expect(#Collectibles.new(spec).rarities == 3, "the base spec is untouched")
	end)

	t.test("followers bond overnight at half rate, capped at 8 hours", function()
		local data = Rules.defaults()
		data.roster = { c1 = { id = "ember_fox", bond = 0, following = true } }
		data.roster.c2 = { id = "frost_owl", bond = 5 }
		t.expect(Hooks.offlineBond(Config, data, T0) == 0 and data.lastSeen == T0, "first join")
		t.expect(Hooks.offlineBond(Config, data, T0 + 600) == 300 and data.roster.c1.bond == 300)
		t.expect(data.roster.c2.bond == 5, "only followers bond")
		t.expect(Hooks.offlineBond(Config, data, T0 + 600 + 3 * 86400) == 8 * 3600 / 2)
		t.expect(Hooks.offlineBond(Config, data, T0) == 0, "a clock going back pays nothing")
		t.expect(Rules.migrations[1]({ roster = {} }).lastSeen == 0)
	end)

	t.test("LiveEvents runs the Surge exactly when the banner says so", function()
		for minute = 0, 24 * 60 do
			local now = T0 + minute * 60 + 7
			local running = #LiveEvents.active(Hooks.surgeEvents(now), now) > 0
			t.expect(running == (Hooks.surge(now)), `minute {minute}`)
		end
		t.expect(#LiveEvents.validate(Hooks.surgeEvents(T0)) == 0, "valid events")
	end)
end
