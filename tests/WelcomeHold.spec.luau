-- WelcomeHold (#1187): the held away pay is paid exactly once: claim (x2), wait or leave.
local WelcomeHold = require("../templates/simulator/src/server/WelcomeHold")
local W = require("../templates/simulator/src/shared/WelcomeBack")

local CONFIG = {
	train = { currency = "Breeze" },
	monetization = { passes = { { id = 9, name = "Double Breeze", perk = { bonus = 1 } } } },
}

local function always(v: any)
	return function()
		return v
	end
end

local function rig(owns: boolean)
	local r = { fired = {}, grants = {}, events = {}, later = {}, data = { lastSeen = 1000 } }
	r.player = { UserId = 1 } :: any
	r.welcome = WelcomeHold.start({
		rules = W,
		config = CONFIG,
		offline = { cap = 8 * 3600, min = 60 },
		hooks = {
			FireClient = function(_, _, ...)
				table.insert(r.fired, { ... })
			end,
		},
		remote = function(_, _, handler)
			r.claim = handler
		end,
		data = always(r.data),
		economy = {
			apply = function(_, _, _, delta)
				table.insert(r.grants, delta.amount)
				return true
			end,
			balance = always(0),
		},
		owns = always(owns),
		analytics = {
			economy = function() end,
			custom = function(_, name, value)
				table.insert(r.events, `{name}={value}`)
			end,
		},
		quest = function() end,
		delay = function(_, fn)
			table.insert(r.later, fn)
		end,
	} :: any)
	return r
end

return function(t)
	t.test("a held pay waits for the claim, which pays x2 once and frees lastSeen", function()
		local r = rig(true)
		t.expect(r.welcome.join(r.player, r.data, 500, 1000 + 7200))
		t.expect(#r.grants == 0 and r.welcome.held(r.player) and r.data.lastSeen == 1000)
		t.expect(r.fired[1][1] == "welcome" and r.fired[1][2] == 500 and r.fired[1][4] == true)
		r.claim(r.player, r.data)
		r.claim(r.player, r.data)
		r.later[1]()
		r.welcome.leave(r.player)
		t.expect(#r.grants == 1 and r.grants[1] == 1000, `{#r.grants} grants`)
		t.expect(not r.welcome.held(r.player) and r.data.lastSeen > 1000 and r.fired[1][3] == 7200)
		t.expect(table.concat(r.fired[2], " ") == "welcomePaid 1000")
		t.expect(r.events[1] == "WelcomeShown=120" and r.events[2] == "WelcomeClaimed=2")
	end)

	t.test("unclaimed: plain pay after the wait; on leave; nothing to pay holds nothing", function()
		local r = rig(false)
		r.welcome.join(r.player, r.data, 500, 1000 + 7200)
		r.later[1]()
		t.expect(
			r.fired[1][4] == false and r.grants[1] == 500 and r.events[2] == "WelcomeAutoPaid=1"
		)
		local q = rig(true)
		q.welcome.join(q.player, q.data, 500, 1000 + 600)
		q.welcome.leave(q.player)
		t.expect(#q.grants == 1 and q.grants[1] == 1000, "a held x2 pays on leave")
		t.expect(not q.welcome.join(q.player, q.data, 0, 9000) and #q.fired == 2)
	end)

	t.test("welcome payload sends saved daily streak only after a prior claim", function()
		local fresh = rig(false)
		fresh.welcome.join(fresh.player, fresh.data, 500, 1000 + 600, {
			day = 1,
			reward = 500,
			ready = true,
		})
		t.expect(
			fresh.fired[1][5] == 0 and fresh.fired[1][6] == 0,
			"unclaimed day 1 does not show a fake streak"
		)
		local returning = rig(false)
		returning.data.daily = { day = 10, streak = 3 }
		returning.welcome.join(returning.player, returning.data, 500, 1000 + 600, {
			day = 4,
			reward = 1000,
			ready = true,
		})
		t.expect(
			returning.fired[1][5] == 3 and returning.fired[1][6] == 1000,
			"saved streak day and ready reward are sent"
		)
	end)
end
