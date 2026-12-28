-- The placement helpers (#1611 redesign): equipped tower critters become tray cards,
-- cheapest first; a pad is free while no tower owns it; near() picks the closest pad.
local Defence = require("../templates/simulator/src/shared/Defence")
local DefencePlacement = require("../templates/simulator/src/client/DefencePlacement")
local Layout = require("../templates/simulator/src/shared/DefenceLayout")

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
end
