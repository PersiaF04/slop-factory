-- The Sovereign raid (#981): shields from the player count, dive weighting, one payout each.
local Rules = require("../templates/simulator/src/shared/Rules")
local Raid = require("../templates/simulator/src/server/Raid")

local ana, bo = { Name = "ana" }, { Name = "bo" }
local RAID: any = { every = 1000, length = 100, warn = 50, shields = 1, perPlayer = 0 }
RAID.taps, RAID.dive, RAID.join, RAID.perShield, RAID.win, RAID.winMinutes = 4, 3, 10, 5, 100, 2
local EVENT = { starts = 0, ends = 99999, currency = "Static", raid = RAID }
local CONFIG = { train = { currency = "Breeze" }, event = EVENT }

local function make(shields: number?)
	RAID.shields = shields or 1
	local paid, log, attr, left = {}, {}, {}, {}
	local raid = Raid.new(CONFIG, Rules, {
		players = function()
			return { ana, bo }
		end,
		pay = function(p, currency, amount)
			paid[`{p.Name}:{currency}`] = (paid[`{p.Name}:{currency}`] or 0) + amount
		end,
		income = function()
			return 3
		end,
		canDive = function(p)
			return p == ana
		end,
		spawn = function(n)
			table.insert(log, `spawn {n}`)
		end,
		ended = function(won, joined)
			table.insert(log, `{if won then "won" else "lost"} {#joined}`)
		end,
		publish = function(p, state)
			log.state, log[p.Name], log.sends = state, state, (log.sends or 0) + 1
		end,
		session = { -- shared/MinigameSession's shape, recorded per player
			enter = function(player, id)
				attr[player] = id
			end,
			leave = function(player, id)
				attr[player] = nil
				left[player] = id -- the guarded leave takes the game's id (#1939)
			end,
		},
	})
	return raid, paid, log, attr, left
end

return function(t)
	t.test("the raid opens on its clock with shields for the server", function()
		local raid, _, log = make()
		raid.tick(1950) -- warn
		t.expect(log.state.phase == "warn" and #log == 0, "no shields before the raid")
		t.expect(not raid.tap(ana, 1, false, 1960), "nothing to tap in the warning")
		raid.tick(2010)
		t.expect(log[1] == "spawn 1" and log.state.phase == "on" and log.state.left == 90)
		t.expect(log.state.shields == 1, "one shield left")
	end)
	t.test("taps break a shield; a Hammer dive counts as several, a fake one as one", function()
		local raid, paid = make(2)
		t.expect(raid.tap(bo, 1, true, 10) and raid.tap(bo, 1, true, 11), "bo has no Hammer")
		t.expect(raid.tap(ana, 1, true, 12), "ana's dive: 3 taps, shield 1 down")
		t.expect(not raid.tap(ana, 1, false, 13), "a broken shield takes no taps")
		t.expect(raid.state(13).shields == 1, "one of two left")
		t.expect(paid["ana:Static"] == 15 and paid["bo:Static"] == 15, "join + perShield each")
	end)
	t.test("breaking every shield in time wins, paying once with Breeze income", function()
		local raid, paid, log = make()
		for i = 1, 4 do
			raid.tap(bo, 1, false, 10 + i)
		end
		t.expect(log[2] == "won 1", tostring(log[2]))
		t.expect(paid["bo:Static"] == 10 + 5 + 100, "join, shield, win")
		t.expect(paid["bo:Breeze"] == 3 * 60 * 2, "two minutes of bo's own income")
		raid.tick(50)
		raid.tick(150)
		t.expect(#log == 2 and paid["bo:Static"] == 115, "no second payout or end")
	end)
	t.test("running out of time loses; the next hour starts fresh", function()
		local raid, paid, log = make()
		raid.tap(ana, 1, false, 10)
		raid.tick(120)
		t.expect(log[2] == "lost 1" and paid["ana:Static"] == 10, "join only")
		raid.tick(130)
		t.expect(#log == 2, "lost once")
		t.expect(raid.tap(ana, 1, false, 1010) and paid["ana:Static"] == 20, "rejoin next raid")
	end)
	t.test("Raid Revive's rejoin counts a player in a live raid only", function()
		local raid, paid, log = make()
		t.expect(not raid.rejoin(ana), "no raid yet")
		raid.tap(bo, 1, false, 10)
		t.expect(raid.rejoin(ana) and paid["ana:Static"] == nil, "in again, no second join pay")
		for i = 2, 4 do
			raid.tap(bo, 1, false, 10 + i)
		end
		t.expect(log[2] == "won 2" and paid["ana:Static"] == 100, "the win pays the revived")
	end)
	t.test("joining marks the session; the raid's end or a drop clears it", function()
		local raid, _, _, attr = make(2)
		raid.tap(ana, 1, false, 10)
		t.expect(attr[ana] == "raid", "the first tap marks the raider")
		raid.rejoin(bo)
		t.expect(attr[bo] == "raid", "a revived raider marks too")
		raid.forget(bo)
		t.expect(not attr[bo], "a drop clears the mark")
		for i = 2, 4 do
			raid.tap(ana, 1, false, 10 + i)
		end
		for i = 1, 4 do
			raid.tap(ana, 2, false, 20 + i)
		end
		t.expect(not attr[ana], "the last shield down ends every mark")
		-- A raid that times out unmarks too.
		local raid2, _, _, attr2 = make(2)
		raid2.tap(ana, 1, false, 10)
		raid2.tick(120)
		t.expect(not attr2[ana], "a lost raid clears the mark")
	end)
	t.test("RaidSync batches taps: one sync a second, with the party and your rank", function()
		local raid, _, log = make(3)
		raid.tick(10)
		local sends = log.sends
		raid.tap(bo, 1, false, 11)
		raid.tap(ana, 1, true, 11) -- a dive: 3 damage
		raid.tap(ana, 2, false, 11)
		t.expect(log.sends == sends + 2, `one sync for the second's batch, got {log.sends - sends}`)
		raid.tick(12)
		t.expect(log.sends == sends + 4, "the rest of the batch goes out next second")
		local party = log.ana.party
		t.expect(
			#party == 2 and party[1].name == "ana" and party[1].taps == 4 and party[2].taps == 1
		)
		t.expect(log.ana.me.rank == 1 and log.bo.me.rank == 2 and log.bo.me.taps == 1)
		raid.tick(13)
		t.expect(log.sends == sends + 4, "nothing new, no sync")
		raid.forget(ana)
		raid.tick(14)
		t.expect(#log.bo.party == 1 and log.bo.me.rank == 1, "a leaver drops off the list")
	end)
	t.test("the result rides RaidSync until the next warning; a late joiner gets a sync", function()
		local raid, _, log = make()
		for i = 1, 4 do
			raid.tap(bo, 1, false, 10 + i)
		end
		raid.tick(15)
		t.expect(log.bo.result == "won" and log.bo.shields == 0)
		raid.tick(120)
		t.expect(log.bo.phase == "off" and log.bo.result == "won", "the card's word stays after")
		raid.tick(960)
		t.expect(log.bo.phase == "warn" and log.bo.result == nil, "cleared for the next raid")
		log.ana = nil
		raid.sync(ana, 961)
		t.expect(
			log.ana and log.ana.phase == "warn" and log.ana.me == nil,
			"the late joiner's sync"
		)
	end)
	t.test("off outside the event", function()
		local raid, _, log = make()
		EVENT.ends = 5
		raid.tick(10)
		t.expect(#log == 0 and not raid.tap(ana, 1, false, 11), "no raid after the event")
		EVENT.ends = 99999
	end)
	t.test("no warning for a raid whose start the event end cancels", function()
		local raid, _, log = make()
		EVENT.ends = 1000 -- at 950 the clock would warn about the cancelled 1000 start
		raid.tick(950)
		t.expect(log.state.phase == "off", tostring(log.state.phase))
		EVENT.ends = 1001 -- one second of raid remains inside, so the warning is honest
		raid.tick(950)
		t.expect(log.state.phase == "warn" and log.state.left == 50, tostring(log.state.phase))
		EVENT.ends = 99999
	end)
end
