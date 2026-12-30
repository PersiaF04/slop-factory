-- DailyTrio (#888): three seeded minigame challenges a day, a claimed-in-order ladder, tomorrow.
local DailyTrio = require("../templates/simulator/src/shared/DailyTrio")
local Config = require("../templates/simulator/src/shared/Config")
local KiteRush = require("../games/kite-rush/Config")

local POOL = { "race", "catch", "obby", "rings", "raid" }
local NOW = 20816 * 86400 + 3600

return function(t)
	t.test("picks three distinct pool games, the same for a day, rotating across days", function()
		local a, seen = DailyTrio.picks(20816, POOL), false
		t.expect(#a == 3 and a[1] ~= a[2] and a[2] ~= a[3] and a[1] ~= a[3], "three distinct")
		t.expect(table.concat(DailyTrio.picks(20816, POOL)) == table.concat(a), "stable")
		for d = 20817, 20830 do
			seen = seen or table.concat(DailyTrio.picks(d, POOL)) ~= table.concat(a)
		end
		t.expect(seen, "rotates")
		t.expect(
			#DailyTrio.picks(1, { "obby" }) == 1 and #DailyTrio.picks(1, {}) == 0,
			"small pool"
		)
		t.expect(#POOL == 5, "pool left untouched")
	end)
	t.test("runs fill their slot's goal; a star slot needs a star or a win", function()
		local data, ids = {}, DailyTrio.picks(20816, POOL)
		t.expect(not DailyTrio.record(data, POOL, { id = "nope" }, NOW), "other game")
		t.expect(DailyTrio.record(data, POOL, { id = ids[1], stars = 0 }, NOW), "slot 1")
		t.expect(not DailyTrio.record(data, POOL, { id = ids[1] }, NOW), "slot 1 capped")
		DailyTrio.record(data, POOL, { id = ids[2] }, NOW)
		DailyTrio.record(data, POOL, { id = ids[2] }, NOW)
		t.expect(
			not DailyTrio.record(data, POOL, { id = ids[3], stars = 0, outcome = "loss" }, NOW)
		)
		t.expect(DailyTrio.done(data, POOL, NOW) == 2, "two done")
		t.expect(
			DailyTrio.record(data, POOL, { id = ids[3], outcome = "win" }, NOW),
			"a win counts"
		)
		t.expect(DailyTrio.done(data, POOL, NOW) == 3, "trio done")
	end)
	t.test("the ladder claims in order, once, and resets with the UTC day", function()
		local data, ids = {}, DailyTrio.picks(20816, POOL)
		t.expect(DailyTrio.claim(data, POOL, NOW) == nil, "nothing done")
		DailyTrio.record(data, POOL, { id = ids[1] }, NOW)
		local rung, reward = DailyTrio.claim(data, POOL, NOW)
		t.expect(rung == 1 and reward.currency == "Gems" and reward.amount == 5, "rung 1")
		t.expect(DailyTrio.claim(data, POOL, NOW) == nil, "rung 2 waits")
		local view = DailyTrio.view(data, POOL, NOW)
		t.expect(view.claimed == 1 and not view.ready and view.rows[1].done, "view")
		t.expect(view.nextAt == 20817 * 86400 and #view.tomorrow == 3, "reset + tomorrow")
		t.expect(table.concat(view.tomorrow) == table.concat(DailyTrio.picks(20817, POOL)))
		local next = DailyTrio.view(data, POOL, NOW + 86400)
		t.expect(next.claimed == 0 and next.rows[1].got == 0, "a new day starts fresh")
	end)
	t.test("the ladder pays a currency every simulator game has", function()
		for _, reward in DailyTrio.LADDER do
			t.expect(table.find(Config.currencies, reward.currency) ~= nil, "template")
			t.expect(table.find(KiteRush.currencies, reward.currency) ~= nil, "Kite Rush")
		end
	end)
end
