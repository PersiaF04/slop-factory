-- Critter Index slot looks (#1177, redrawn for #1562): silhouettes for undiscovered critters,
-- lively rarity frames and tints, and text that follows shared/TextInk (ink only on the light
-- card, white with a thin ink outline everywhere else). The rarity word stays on the ribbon.
-- #1562 retired the old "ribbon ink reads at 4.5:1 on the rarity colour" check: the ribbon text
-- is white with an ink outline now (TextInk, Persia 12-27), so the outline carries it; the
-- specs below check that rule and the card text's contrast instead.
local fs = require("@lune/fs")
local Config = require("../games/kite-rush/Config")
local CritterSlot = require("../templates/simulator/src/client/ui/CritterSlot")
local RewardFx = require("../packages/framework/src/RewardFx")
local TextInk = require("../templates/simulator/src/shared/TextInk")
local Theme = require("../templates/simulator/src/shared/Theme")

local function entry(found: boolean, count: number): any
	return { id = "gale_moth", name = "gale Moth", rarity = "Rare", found = found, count = count }
end

local function spread(hex: string): number
	local c =
		{ tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16) }
	return math.max(c[1], c[2], c[3]) - math.min(c[1], c[2], c[3])
end

return function(t)
	local rare = RewardFx.rarityColour(Config.collection.rarities, "Rare")

	t.test("an undiscovered critter is an ink silhouette on a deep sky card", function()
		local look = CritterSlot.look(Theme, entry(false, 0), rare, "???")
		t.expect(look.disc == Theme.base.ink and look.mark == "?" and look.name == "???", look.name)
		t.expect(look.frame == rare and look.ring == rare, "the rarity shows before it is found")
		t.expect(Theme.contrast(Theme.base.chalk, look.face) >= 4.5, `??? reads on {look.face}`)
		t.expect(look.nameInk == Theme.base.chalk and look.nameEdge > 0, "white, outlined")
		t.expect(look.count == "", "no duplicate tag")
	end)

	t.test("a found critter shows its name in ink on a light rarity card", function()
		local look = CritterSlot.look(Theme, entry(true, 3), rare, "???")
		t.expect(look.name == "gale Moth" and look.mark == "G", look.mark)
		t.expect(look.disc ~= rare and look.ring ~= rare, "a calm portrait fill with a rarity rim")
		t.expect(look.face ~= Theme.base.paper, "the card is lightly tinted, not plain paper")
		t.expect(TextInk.decide(look.nameInk, look.face).outline == 0, "ink sits on a light card")
		t.expect(look.nameEdge == 0, "no dark outline on the light card")
		t.expect(Theme.contrast(look.nameInk, look.face) >= 4.5, `name on {look.face}`)
		t.expect(look.count == "x3", look.count)
		t.expect(CritterSlot.look(Theme, entry(true, 1), rare, "?").count == "", "one is no tag")
	end)

	t.test("found cells use pooled still mesh portraits, never a direct ViewportFrame", function()
		local s = fs.readFile("templates/simulator/src/client/ui/CritterSlot.luau")
		t.expect(s:find('lease("critterViewport")', 1, true) ~= nil, "the slot leases a portrait")
		t.expect(s:find('Instance.new("ViewportFrame")', 1, true) == nil, "FxPool owns the frame")
		t.expect(
			s:find("WorldModel", 1, true) ~= nil and s:find("GetBoundingBox", 1, true) ~= nil,
			"the mesh fills the portrait"
		)
	end)

	t.test("every rarity is lively and both card faces read", function()
		t.expect(CritterSlot.OUTLINE == TextInk.OUTLINE, "the outline is TextInk's")
		for _, r in Config.collection.rarities do
			local hex = RewardFx.rarityColour(Config.collection.rarities, r.name)
			local found = CritterSlot.look(Theme, entry(true, 1), hex, "???")
			local hidden = CritterSlot.look(Theme, entry(false, 0), hex, "???")
			t.expect(spread(found.frame) >= CritterSlot.DULL, `{r.name} is not grey: {found.frame}`)
			t.expect(Theme.contrast(Theme.base.ink, found.face) >= 4.5, `{r.name} found card`)
			t.expect(Theme.contrast(Theme.base.chalk, hidden.face) >= 4.5, `{r.name} hidden card`)
		end
		t.expect(CritterSlot.tone("#bebec8") == CritterSlot.LIVELY, "grey Common turns mint")
		t.expect(CritterSlot.tone("#5aa5ff") == "#5aa5ff", "a bright colour stays")
	end)
end
