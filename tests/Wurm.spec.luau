-- The Mega-Wurm's state machine (#1017): rumble, erupt with HP 20 + 8 per player, ring hits on
-- a per-ring cooldown, DEFEATED pays hitters and survivors, BURROWED pays hitters half.
local Config = require("../games/kite-rush/Config")
local Rules = require("../templates/simulator/src/shared/Rules")
local Wurm = require("../templates/simulator/src/server/Wurm")

local VIEW = Rules.eventView(Config, "dune")
local EVERY = VIEW.event.wurm.every
local ERUPT = EVERY * 100 + VIEW.event.wurm.warn -- the first second of an eruption

local function rig(players: { string })
	local r =
		{ paid = {}, progress = {}, ended = {}, spawned = 0, published = 0, players = players }
	r.wurm = Wurm.new(VIEW, Rules, {
		players = function()
			return players
		end,
		pay = function(p, spice, minutes)
			r.paid[p] = { spice = spice, minutes = minutes }
		end,
		placeId = Config.publish.devPlaceId, -- the Dev place keeps the event on
		progress = function(p, kind, n)
			r.progress[p] = `{kind}:{n}`
		end,
		spawn = function(hp)
			r.spawned = hp
		end,
		ended = function(outcome)
			table.insert(r.ended, outcome)
		end,
		publish = function()
			r.published += 1
		end,
	})
	return r
end

return function(t)
	t.test("no hits while it rumbles; it surfaces with 20 + 8 per player", function()
		local r = rig({ "a", "b" })
		t.expect(not r.wurm.hit("a", 1, true, 1, ERUPT - 30), "rumbling: not out yet")
		r.wurm.tick(ERUPT)
		t.expect(r.spawned == 36 and r.wurm.state(ERUPT).phase == "erupt" and r.wurm.live())
	end)
	t.test("a ring counts once per 3 s per player, only gliding and close", function()
		local r = rig({ "a" })
		r.wurm.tick(ERUPT)
		t.expect(r.wurm.hit("a", 1, true, 2, ERUPT + 1))
		t.expect(not r.wurm.hit("a", 1, true, 2, ERUPT + 3), "ring 1 cools down")
		t.expect(r.wurm.hit("a", 2, true, 2, ERUPT + 3), "ring 2 is its own")
		t.expect(not r.wurm.hit("a", 3, false, 2, ERUPT + 3), "not gliding")
		t.expect(not r.wurm.hit("a", 3, true, 9, ERUPT + 3), "past 8 studs")
		t.expect(r.wurm.state(ERUPT + 3).hp == 26)
	end)
	t.test("beaten: hitters get 2,500 + 100 a hit + 10 min, survivors 500", function()
		local r = rig({ "a", "b" })
		r.wurm.tick(ERUPT)
		local at = ERUPT
		for i = 1, 36 do
			at += if i % 4 == 1 then 3 else 0
			t.expect(r.wurm.hit("a", (i - 1) % 4 + 1, true, 1, at), `hit {i}`)
		end
		t.expect(r.ended[1] == "defeated" and not r.wurm.live())
		t.expect(next(r.paid) == nil and next(r.progress) == nil, "nothing paid until the end")
		t.expect(r.wurm.state(at).phase == "defeated", "the rest of the window says so")
		t.expect(not r.wurm.hit("a", 1, true, 1, at + 3), "beaten: no more hits")
		r.players[2] = "c" -- b leaves before the eruption ends, c arrives
		r.wurm.tick(ERUPT + VIEW.event.wurm.length)
		t.expect(r.paid.a.spice == 4500 and r.paid.a.minutes == 10, "36 hits cap at 20")
		t.expect(r.paid.c.spice == 500 and r.paid.c.minutes == 0, "here at the end: a survivor")
		t.expect(r.paid.b == nil, "gone before the end: nothing")
		t.expect(r.progress.a == "wurmHits:36" and #r.ended == 1, "settled once")
	end)
	t.test("time runs out: it burrows, hitters get half, the next one surfaces", function()
		local r = rig({ "a", "b" })
		r.wurm.tick(ERUPT)
		r.wurm.hit("a", 1, true, 1, ERUPT + 1)
		r.wurm.tick(ERUPT + VIEW.event.wurm.length)
		t.expect(r.ended[1] == "burrowed" and r.paid.a.spice == 1300 and r.paid.a.minutes == 5)
		t.expect(r.paid.b == nil, "no hits, burrowed: nothing")
		t.expect(r.wurm.state(ERUPT + VIEW.event.wurm.length).phase == "idle")
		r.wurm.tick(ERUPT + EVERY)
		t.expect(r.wurm.live() and r.spawned == 36, "the next half hour's Wurm")
	end)
end
