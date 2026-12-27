-- World glows (#1143): which critters are rare enough, and the chests ready to claim.
local fs = require("@lune/fs")
local Glow = require("../templates/simulator/src/shared/Glow")

local Rules = require("../templates/simulator/src/shared/Rules")
local EventEgg = require("../templates/simulator/src/shared/EventEgg")
local KiteRush = require("../games/kite-rush/Config")
local DuneLoot = require("../templates/simulator/src/server/DuneLoot")

local COLLECTION = {
	rarities = {
		{ name = "Common" },
		{ name = "Rare" },
		{ name = "Legendary" },
		{ name = "Mythic" },
	},
	collectibles = {
		{ id = "puff", rarity = "Common" },
		{ id = "moth", rarity = "Rare" },
		{ id = "ray", rarity = "Legendary" },
		{ id = "comet", rarity = "Mythic" },
	},
}

return function(t)
	t.test("the top two tiers glow, event critters too, and unknown ones never do", function()
		local c = COLLECTION
		t.expect(not Glow.rare(c, "puff") and not Glow.rare(c, "moth"), "common, rare")
		t.expect(Glow.rare(c, "ray") and Glow.rare(c, "comet"), "legendary, mythic")
		t.expect(not Glow.rare(c, "nobody") and not Glow.rare({}, "ray"), "unknown, none")
		local two = { rarities = { { name = "A" }, { name = "B" } } }
		two.collectibles = { { id = "a", rarity = "A" }, { id = "b", rarity = "B" } }
		t.expect(not Glow.rare(two, "a") and Glow.rare(two, "b"), "two tiers: only the top")
		local events, rare, plain = EventEgg.collection(KiteRush), 0, 0
		for _, critter in events.collectibles do
			if critter.event then
				local top = critter.rarity == "Legendary" or critter.rarity == "Mythic"
				t.expect(Glow.rare(events, critter.id) == top, `{critter.id} ({critter.rarity})`)
				rare, plain = rare + (if top then 1 else 0), plain + (if top then 0 else 1)
			end
		end
		t.expect(rare > 0 and plain > 0, "Kite Rush has rare and common event critters")
	end)

	t.test("ObbyReady names the zones whose chest pays now, on the server's cooldown", function()
		local zones, now = { "storm", "meadow", "cliffs" }, 100000
		local data = { obby = {} }
		local function ready(at: number): string
			return Glow.ready(zones, function(zone)
				return Rules.obbyLeft(data, KiteRush, zone, at)
			end)
		end
		t.expect(ready(now) == "cliffs,meadow,storm", "before any claim, sorted")
		data.obby.meadow = now -- just claimed
		local wait = Rules.obbyLeft(data, KiteRush, "meadow", now)
		t.expect(wait > 0 and ready(now) == "cliffs,storm", "cooling down")
		t.expect(ready(now + wait - 1) == "cliffs,storm", "a second early")
		t.expect(ready(now + wait) == "cliffs,meadow,storm", "ready again once the cooldown ends")
	end)

	t.test("MesaReady names the mesa chests that would pay, off DuneLoot's refill", function()
		local view = Rules.eventView(KiteRush, "dune")
		local loot = DuneLoot.new({
			config = view,
			rules = Rules,
			thermals = {},
			radius = 1,
			pay = function()
				return true
			end,
			progress = function() end,
			notify = function() end,
		})
		local who, now = {}, 500
		local function ready(at: number): string
			return Glow.ready({ 1, 2, 3 }, function(i)
				return loot.left(who, i, at)
			end)
		end
		t.expect(ready(now) == "1,2,3", "all full on arrival")
		t.expect(
			loot.open(who, {}, 2, now) and ready(now) == "1,3",
			"a claimed chest stops glowing"
		)
		t.expect(ready(now + DuneLoot.REFILL) == "1,2,3", "and glows again once it refills")
	end)

	t.test("both servers publish their ready lists, and mesa chests carry their index", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			string.find(
				server,
				'player:SetAttribute("ObbyReady", data and Glow.ready(zones',
				1,
				true
			)
		)
		local dune = fs.readFile("templates/simulator/src/server/Dune.luau")
		t.expect(string.find(dune, 'chest.box:SetAttribute("Mesa", i)', 1, true), "indexed")
		t.expect(string.find(dune, '"MesaReady",', 1, true), "MesaReady each poll")
	end)
end
