-- CoinFly (#1138): a reward bursts into 4-8 coins 20-50 ms apart and arcs into its counter,
-- which holds its number until they land, merges grants mid-flight, and counts up once.
local CoinBurst = require("../templates/simulator/src/shared/CoinBurst")
local CoinFly = require("../templates/simulator/src/client/ui/CoinFly")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig(enabled: boolean)
	local bursts, sets, waits, balance = {}, {}, {}, { Gems = 0 }
	local st = { running = false } -- the session attribute's stand-in
	local fly = CoinFly.new({
		fx = {
			coins = function(from, to, o)
				table.insert(bursts, { from = from, to = to, o = o })
				return o.count
			end,
		},
		motion = {
			enabled = function()
				return enabled
			end,
		},
		delay = function(seconds, fn)
			table.insert(waits, { seconds = seconds, fn = fn })
		end,
		rules = CoinBurst,
		from = function()
			return "centre"
		end,
		disc = function(currency)
			return Theme.base[Icons.currency(currency).chit]
		end,
		inRun = function()
			return st.running
		end,
	}, {
		counters = {
			Gems = {
				frame = { Visible = true },
				anchor = function()
					return "gems counter"
				end,
				set = function(v, up)
					table.insert(sets, { v = v, up = up })
				end,
			},
			Static = { frame = { Visible = false } }, -- the event pill, its event not running
		},
		have = function(currency)
			return balance[currency]
		end,
	})
	return fly, bursts, sets, waits, balance, st
end

return function(t)
	t.test("coins fly into the counter and the landing counts up to the latest", function()
		local fly, bursts, sets, waits, balance = rig(true)
		balance.Gems = 5
		fly.gain("Gems", 5)
		local burst = bursts[1]
		t.expect(burst.from == "centre" and burst.to == "gems counter", "centre to counter")
		t.expect(
			burst.o.count == 1 and burst.o.gap == CoinBurst.gap(1),
			"1 coin for a 1-digit grant"
		)
		t.expect(burst.o.disc == Theme.base.skyDeep, "paper in the gem medallion's colour")
		t.expect(fly.held("Gems") and #sets == 0, "the number holds while they fly")
		balance.Gems = 35
		fly.gain("Gems", 30)
		t.expect(#bursts == 1, "a second grant mid-flight joins the first burst")
		burst.o.done()
		t.expect(#sets == 1 and sets[1].v == 35 and sets[1].up, "counts up to both grants")
		t.expect(not fly.held("Gems"), "released")
		waits[1].fn()
		t.expect(waits[1].seconds == CoinBurst.HOLD and #sets == 1, "the fallback is spent")
		fly.gain("Gems", 10)
		t.expect(#bursts == 2 and fly.held("Gems"), "a later grant flies again")
		waits[2].fn() -- its tweens were lost
		t.expect(#sets == 2 and not fly.held("Gems"), "the fallback still lands the number")
	end)

	t.test("reduced motion, a hidden counter or no grant: nothing flies, nothing holds", function()
		local fly, bursts, _, waits = rig(false)
		fly.gain("Gems", 50)
		t.expect(#bursts == 0 and not fly.held("Gems") and #waits == 0, "updates in place")
		local on, flown = rig(true)
		on.gain("Static", 50)
		on.gain("Shards", 50) -- no counter on this HUD
		on.gain("Gems", 0)
		t.expect(#flown == 0 and not on.held("Static") and not on.held("Gems"), "no burst")
	end)

	t.test("a session holds fly-ins; the close flies them merged (#1917)", function()
		local fly, bursts, _, _, balance, st = rig(true)
		st.running = true -- the result card's phase: the HUD is hidden
		fly.gain("Gems", 15)
		fly.gain("Gems", 10)
		t.expect(#bursts == 0, "no flash at the hidden counter's anchor")
		st.running = false -- "closed": the attribute cleared, the plaza HUD is back
		fly.flush()
		balance.Gems = 25
		t.expect(#bursts == 1 and bursts[1].o.count == CoinBurst.count(25), "one merged flight")
		bursts[1].o.done()
		fly.flush() -- empty now: nothing double-flies
		t.expect(#bursts == 1, "the queue drained once")
	end)
end
