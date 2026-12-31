-- SpinBank (#2185): the always-running hourly bank, its cap exceptions, gem skip and migration.
local SpinBank = require("../templates/simulator/src/shared/SpinBank")

local PRIZES = {
	{ name = "Small", weight = 15, amount = 1 },
	{ name = "Big", weight = 4, amount = 5 },
	{ name = "Huge", weight = 1, amount = 20 },
}

return function(t)
	t.test("the timer accrues with no Train taps and spins bank while unspent", function()
		local data = {}
		SpinBank.tick(data, 1, 3599, 3600, 10)
		t.expect(SpinBank.bank(data, 1) == 0 and SpinBank.left(data, 1, 3600) == 1)
		SpinBank.tick(data, 1, 1, 3600, 10)
		t.expect(SpinBank.bank(data, 1) == 1 and SpinBank.left(data, 1, 3600) == 3600)
		SpinBank.tick(data, 1, 7200, 3600, 10)
		t.expect(SpinBank.bank(data, 1) == 3, "two more full hours")
	end)

	t.test("the cap stops only timer spins; rewards and purchases ignore it", function()
		local data = {}
		SpinBank.tick(data, 1, 11 * 3600, 3600, 10)
		t.expect(SpinBank.bank(data, 1) == 10, "the eleventh timer spin is lost")
		SpinBank.grant(data, 1, 2)
		SpinBank.grant(data, 1, 5, true)
		t.expect(SpinBank.bank(data, 1) == 17 and SpinBank.paid(data, 1) == 5)
	end)

	t.test("a gem skip is priced by whole minutes left and respects the cap", function()
		local data = {}
		SpinBank.tick(data, 1, 1801, 3600, 10)
		t.expect(SpinBank.skipCost(data, 1, 3600, 1) == 30, "1799 s left is 30 minutes")
		t.expect(SpinBank.finish(data, 1, 10) and SpinBank.bank(data, 1) == 1)
		t.expect(SpinBank.left(data, 1, 3600) == 3600, "the next hour restarts")
		data.spin.bank = 10
		t.expect(not SpinBank.finish(data, 1, 10), "full bank: no sale")
	end)

	t.test("unpaid spins spend first; a restricted paid spin pays fixed", function()
		local data, rolled = {}, 0
		local function random()
			rolled += 1
			return 0
		end
		SpinBank.grant(data, 1, 1)
		SpinBank.grant(data, 1, 1, true)
		local first, firstPaid = SpinBank.spin(data, 1, PRIZES, random, true)
		t.expect(first and first.name == "Small" and not firstPaid and rolled == 1)
		local bought, paid = SpinBank.spin(data, 1, PRIZES, random, true)
		t.expect(bought and bought.name == "Big" and paid and rolled == 1, "fixed, no roll")
		t.expect(SpinBank.bank(data, 1) == 0 and SpinBank.paid(data, 1) == 0)
	end)

	t.test("an old ready free spin migrates to one banked spin, extras as paid", function()
		local data = { spin = { day = 7, played = 300, used = false, extra = 2 } }
		t.expect(SpinBank.bank(data, 7) == 3 and SpinBank.paid(data, 7) == 2)
		local spent = { spin = { day = 7, played = 900, used = 2, extra = 0 } }
		t.expect(SpinBank.bank(spent, 7) == 0, "spent spins stay spent")
		local stale = { spin = { day = 6, played = 900, used = false, extra = 0 } }
		t.expect(SpinBank.bank(stale, 7) == 0, "yesterday's old spin was already lost")
	end)
end
