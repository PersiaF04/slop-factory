-- Daily Trio on the server (#888): the pool comes from Config, runs move slots and re-sync, a
-- claim pays the next rung once, a failed pay puts the rung back, and every claim re-syncs.
local DailyTrio = require("../templates/simulator/src/shared/DailyTrio")
local Trio = require("../templates/simulator/src/server/Trio")
local Template = require("../templates/simulator/src/shared/Config")
local KiteRush = require("../games/kite-rush/Config")

local NOW = 20816 * 86400 + 60

local function make(config: any, payOk: boolean)
	local data, sent, paid = {}, {}, {}
	local trio = Trio.new(config, {
		rules = DailyTrio,
		now = function()
			return NOW
		end,
		data = function()
			return data
		end,
		publish = function(_, view)
			table.insert(sent, view)
		end,
		pay = function(_, _, reward)
			table.insert(paid, reward)
			return payOk
		end,
	})
	return trio, data, sent, paid
end

return function(t)
	t.test("the pool is the scored minigames each Config turns on", function()
		t.expect(table.concat(Trio.pool(Template), ",") == "obby,race,raid", "template")
		t.expect(table.concat(Trio.pool(KiteRush), ",") == "catch,obby,race,raid", "Kite Rush")
		t.expect(#Trio.pool({}) == 0, "none")
	end)
	t.test("a run moves its slot and re-syncs; another game's run stays quiet", function()
		local trio, _, sent = make(KiteRush, true)
		local first = DailyTrio.picks(DailyTrio.day(NOW), Trio.pool(KiteRush))[1]
		trio.run("p", { id = "nope" })
		trio.run("p", nil)
		t.expect(#sent == 0, "quiet")
		trio.run("p", { id = first, stars = 0 })
		t.expect(#sent == 1 and sent[1].rows[1].done and sent[1].ready, "slot 1 synced")
	end)
	t.test("a claim pays rung one once and re-syncs; a failed pay keeps it", function()
		local trio, data, sent, paid = make(KiteRush, true)
		t.expect(not trio.claim("p") and #paid == 0 and #sent == 1, "nothing to claim")
		trio.run("p", { id = DailyTrio.picks(DailyTrio.day(NOW), Trio.pool(KiteRush))[1] })
		t.expect(trio.claim("p") and paid[1].amount == 5 and data.trio.claimed == 1, "rung 1")
		t.expect(not trio.claim("p") and #paid == 1, "once")
		local again, held = make(KiteRush, false)
		again.run("p", { id = DailyTrio.picks(DailyTrio.day(NOW), Trio.pool(KiteRush))[1] })
		t.expect(not again.claim("p") and held.trio.claimed == 0, "failed pay keeps the rung")
	end)
end
