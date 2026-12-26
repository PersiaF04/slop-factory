-- The Spice-Breeze Awakening's rules (#1017): event views, the event place, the Mega-Wurm's
-- shared clock, its HP, its pay and the ring-pass check.
local Rules = require("../templates/simulator/src/shared/Rules")

local DUNE = {
	id = "dune-1",
	place = "dune",
	name = "D",
	starts = 1000,
	ends = 2000,
	currency = "Spice",
	wurm = { every = 1800, warn = 60, length = 180, hp = 20, perPlayer = 8, reach = 8 },
}
DUNE.wurm.cooldown, DUNE.wurm.win, DUNE.wurm.winMinutes = 3, 2500, 10
DUNE.wurm.perHit, DUNE.wurm.hitCap, DUNE.wurm.survive = 100, 20, 500
local CONFIG = {
	publish = { universeId = 1, devPlaceId = 7, livePlaceId = 8, eventPlaceIds = { dune = 9 } },
	event = { id = "tempest", starts = 0, ends = 1, currency = "Static" },
	events = { DUNE },
}

return function(t)
	t.test("a view runs one listed event as config.event; the rest reads through", function()
		local view = Rules.eventView(CONFIG, "dune")
		t.expect(view.event == DUNE and view.publish == CONFIG.publish)
		t.expect(Rules.eventView(CONFIG, "moon") == nil)
		local all = Rules.events(CONFIG)
		t.expect(#all == 2 and all[1] == CONFIG.event and all[2] == DUNE)
	end)
	t.test("the event place: left out or 0 is none, and its own place is always on", function()
		t.expect(Rules.eventPlaceId(CONFIG, "dune") == 9)
		t.expect(Rules.eventPlaceId({ publish = { eventPlaceIds = { dune = 0 } } }, "dune") == nil)
		t.expect(Rules.eventPlaceId({ publish = {} }, "dune") == nil)
		local view = Rules.eventView(CONFIG, "dune")
		t.expect(not (Rules.event(view, 5000, 8)), "the hub after the window: off")
		t.expect((Rules.event(view, 1500, 8)), "the hub inside the window: on")
		t.expect((Rules.event(view, 5000, 9)), "the dune place itself: on")
	end)
	t.test("the Wurm rumbles 60 s, erupts 180 s, then idles to the next half hour", function()
		local phase, left = Rules.wurm(DUNE, 1800 * 4 + 10)
		t.expect(phase == "rumble" and left == 50, `{phase} {left}`)
		phase, left = Rules.wurm(DUNE, 1800 * 4 + 100)
		t.expect(phase == "erupt" and left == 140, `{phase} {left}`)
		phase, left = Rules.wurm(DUNE, 1800 * 4 + 300)
		t.expect(phase == "idle" and left == 1500, `{phase} {left}`)
		t.expect(Rules.wurm({}, 10) == "idle", "no wurm: idle")
	end)
	t.test("HP is 20 + 8 per player", function()
		t.expect(Rules.wurmHp(DUNE, 0) == 20 and Rules.wurmHp(DUNE, 3) == 44)
	end)
	t.test("pay: hitters win big, survivors 500, a burrowed Wurm pays hitters half", function()
		local spice, minutes = Rules.wurmReward(DUNE, 5, true)
		t.expect(spice == 3000 and minutes == 10, `{spice} {minutes}`)
		t.expect(Rules.wurmReward(DUNE, 50, true) == 4500, "hits cap at 20")
		spice, minutes = Rules.wurmReward(DUNE, 0, true)
		t.expect(spice == 500 and minutes == 0, "a survivor")
		spice, minutes = Rules.wurmReward(DUNE, 5, false)
		t.expect(spice == 1500 and minutes == 5, `burrowed: {spice} {minutes}`)
		t.expect(Rules.wurmReward(DUNE, 0, false) == 0, "burrowed, no hits: nothing")
	end)
	t.test("a ring pass needs a glide, 8 studs and the ring's 3 s cooldown", function()
		t.expect(Rules.wurmRingHit(DUNE, true, 7.9, nil, 10))
		t.expect(not Rules.wurmRingHit(DUNE, false, 1, nil, 10), "walking or falling: no")
		t.expect(not Rules.wurmRingHit(DUNE, true, 8.5, nil, 10), "too far from the centre")
		t.expect(not Rules.wurmRingHit(DUNE, true, 1, 8, 10), "2 s after a hit on that ring")
		t.expect(Rules.wurmRingHit(DUNE, true, 1, 7, 10), "3 s after: again")
	end)
	t.test(
		"quest rewards read in the dune's words: its own hatch, income minutes, the hat",
		function()
			local words = Rules.DUNE_TEXT.reward
			t.expect(Rules.eventReward({ hatch = 1 }, words) == "1 Dune hatch")
			local two = Rules.eventReward({ currency = "Spice", amount = 1500, income = 5 }, words)
			t.expect(two == "1.5K Spice + 5 min of Breeze income", two)
			local five = Rules.eventReward(
				{ hat = "desert_mask", boost = { mult = 2, minutes = 30 } },
				words
			)
			t.expect(five == "the desert mask hat + ×2 Breeze 30 min", five)
			t.expect(
				Rules.eventReward({ hatch = 1 }) == "1 Heroic hatch",
				"the Tempest's words by default"
			)
		end
	)
end
