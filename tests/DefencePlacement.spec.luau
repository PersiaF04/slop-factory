-- The placement helpers (#1611 redesign): equipped tower critters become tray cards,
-- cheapest first; a pad is free while no tower owns it; near() picks the closest pad.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefencePlacement = require("../templates/simulator/src/client/DefencePlacement")
local Layout = require("../templates/simulator/src/shared/DefenceLayout")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	local fx = {
		pet = function(id)
			return ({ gale_moth = { name = "Gale Moth", bonus = 0 } })[id]
				or ({ puff_sprite = { name = "Puff Sprite", bonus = 0 } })[id]
				or { name = "Critter", bonus = 0 }
		end,
		level = function()
			return 2
		end,
		cost = Defence.placementCost,
		towers = Defence.TOWERS,
	}
	local ITEMS = {
		moth = { id = "gale_moth", equipped = true },
		puff = { id = "puff_sprite", equipped = true },
		stored = { id = "gale_moth" }, -- not equipped: no card
		rock = { id = "plain_rock", equipped = true }, -- not a tower: no card
	}
	t.test("cards keep equipped tower critters only, cheapest first", function()
		local cards = DefencePlacement.cards(ITEMS, fx)
		t.expect(#cards == 2, `two cards, got {#cards}`)
		t.expect(cards[1].cost == 40 and cards[1].level == 2 and cards[1].name ~= nil, "stats")
	end)
	t.test("a pad is free until a tower row owns it; near() picks the closest pad", function()
		-- Tower rows as DefenceSync actually sends them (DefenceRun's payload).
		local owned = { seq = 1, towerId = "gale_moth", level = 2, pad = 5, owner = 7, uid = "u1" }
		t.expect(DefencePlacement.free(5, { { seq = 1, pad = 4 } }), "pad 5 free")
		t.expect(not DefencePlacement.free(5, { owned }), "pad 5 owned")
		local p = DefencePlacement.near(Layout.PADS, Layout.PADS[1].x + 2, Layout.PADS[1].z, 10)
		t.expect(p.id == 1, `nearest pad is 1, got {p.id}`)
		t.expect(DefencePlacement.near(Layout.PADS, 0, 200, 10) == nil, "far from every pad: nil")
	end)
	local function rig()
		local shown, sent, ghosts, gates = nil, {}, {}, {}
		local tray = {
			index = 1,
			onPick = nil,
			show = function(cards)
				shown = cards
			end,
			hide = function()
				shown = nil
			end,
			selected = function()
				return "moth"
			end,
		}
		local c = DefencePlacement.new({
			tray = tray,
			fx = fx,
			send = function(uid, padId)
				table.insert(sent, `{uid}@{padId}`)
			end,
			ghost = function(pad, _card, ok)
				table.insert(ghosts, { pad = pad, ok = ok })
			end,
			gate = function(on)
				table.insert(gates, on)
			end,
			tutorialPad = Defence.TUTORIAL.pad,
		}, Layout.PADS)
		return c, tray, function()
			return shown
		end, sent, ghosts, gates
	end
	t.test("a step onto a pad opens the tray; walking off closes it", function()
		local c, _, shown, _, ghosts, gates = rig()
		c.setItems(ITEMS)
		c.step(Layout.PADS[1].x + 2, Layout.PADS[1].z)
		t.expect(shown() ~= nil and #shown() == 2, "tray opened with two cards")
		t.expect(ghosts[#ghosts].pad.id == 1 and ghosts[#ghosts].ok == true, "green ghost")
		t.expect(gates[#gates] == true, "opening enables the Placement context")
		c.step(Layout.PADS[1].x + 40, Layout.PADS[1].z)
		t.expect(shown() == nil and gates[#gates] == false, "walking away bails + disables")
	end)
	t.test("a tapped pad's tray holds while the player stands far off it", function()
		local c, _, shown = rig()
		c.setItems(ITEMS)
		c.tap(1) -- the overview tap, dozens of studs from the pad
		-- The old pad-distance check bailed this tray the next Heartbeat — the A06's
		-- "tray never opened". The leave radius now reads the player's anchor instead.
		c.step(Layout.PADS[1].x + 200, Layout.PADS[1].z)
		t.expect(shown() ~= nil, "standing still keeps the tapped tray open")
		c.step(Layout.PADS[1].x + 260, Layout.PADS[1].z) -- 60 studs off the anchor
		t.expect(shown() == nil, "walking away from the anchor still bails")
	end)
	t.test("the guided run's place and buy steps arm the lit pad's tray", function()
		local c, _, shown, _, ghosts = rig()
		c.setItems(ITEMS)
		c.setState({ step = "place", towers = {} })
		t.expect(
			shown() ~= nil and ghosts[#ghosts].pad.id == Defence.TUTORIAL.pad,
			"the place step opens the tray on the lit pad"
		)
		c.setState({ step = "watch", towers = {} }) -- open trays aren't re-armed
		t.expect(shown() ~= nil, "watch leaves the tray as the player left it")
	end)
	t.test(
		"✓ sends place(uid, padId) on a free pad; an owned pad goes red and swallows it",
		function()
			local c, tray, shown, sent, ghosts = rig()
			c.setItems(ITEMS)
			c.tap(4)
			t.expect(shown() ~= nil, "tap from the overview opens the tray")
			tray.confirm()
			t.expect(sent[1] == "moth@4", sent[1])
			t.expect(shown() == nil, "confirm closes the tray")
			c.setState({
				towers = {
					{ seq = 1, towerId = "gale_moth", level = 1, pad = 5, owner = 7, uid = "u1" },
				},
			})
			c.tap(5)
			t.expect(ghosts[#ghosts].ok == false, "owned pad paints the ring red")
			tray.confirm()
			t.expect(#sent == 1, "no place on an owned pad")
			tray.cancel()
			t.expect(shown() == nil, "✕ bails")
		end
	)
	t.test("a pull past the drag threshold counts; a tap never does", function()
		t.expect(not DefencePlacement.dragged(5, 5), "5px is a tap")
		t.expect(
			DefencePlacement.dragged(24, 0) and DefencePlacement.dragged(0, -40),
			"past the threshold drags"
		)
	end)
	t.test("pad parts report their id; anything else is nil", function()
		t.expect(DefencePlacement.padId("BuildPad7") == 7, "arena build pad → 7")
		t.expect(DefencePlacement.padId("DefencePad7") == 7, "contract pad name → 7")
		t.expect(DefencePlacement.padId("DefencePad") == nil, "join slab → nil")
		t.expect(DefencePlacement.padId("DefenceArena") == nil, "arena → nil")
		t.expect(DefencePlacement.padId("Baseplate") == nil, "ground → nil")
	end)
	t.test("range ring reads tower spec radius, Theme colours, and clears on bail", function()
		for id, spec in Defence.TOWERS do
			local ok = DefencePlacement.ring(spec, true, Theme.base)
			local bad = DefencePlacement.ring(spec, false, Theme.base)
			t.expect(
				ok ~= nil and ok.radius == spec.range and ok.diameter == spec.range * 2,
				`{id} ring matches spec range`
			)
			t.expect(ok ~= nil and ok.color == Theme.base.buy, `{id} valid ring uses Theme.buy`)
			t.expect(
				bad ~= nil and bad.color == Theme.base.close,
				`{id} blocked ring uses Theme.close`
			)
		end
		t.expect(DefencePlacement.ring(nil, true, Theme.base) == nil, "missing spec → nil")
		local c, tray, _, _, ghosts = rig()
		c.setItems(ITEMS)
		c.tap(1)
		t.expect(ghosts[#ghosts].pad ~= nil, "ring active while placing")
		tray.cancel()
		t.expect(ghosts[#ghosts].pad == nil, "ring hidden the moment placement ends")
	end)
end
