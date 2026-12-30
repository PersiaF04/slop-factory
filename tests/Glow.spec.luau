-- World glows (#1143): which critters are rare enough, the chests ready to claim, the nearest five.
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

	t.test("a swap hands back the glows no longer picked and leases the new ones", function()
		local lit = { a = "hlA", b = "hlB", c = "hlC" }
		local release, lease = Glow.swap(lit, { "d", "b", "e" })
		table.sort(release)
		t.expect(#release == 2 and release[1] == "a" and release[2] == "c", "a and c go back")
		t.expect(#lease == 2 and lease[1] == "d" and lease[2] == "e", "nearest first, b kept")
		local none, fresh = Glow.swap({}, {})
		t.expect(#none == 0 and #fresh == 0, "nothing to do")
	end)

	t.test("the nearest five in range, stable on ties", function()
		local dist, order = {}, {}
		for i = 1, 9 do
			dist[`c{i}`], order[`c{i}`] = (10 - i) * 5, i
		end
		dist.far, order.far = Glow.RANGE + 1, 99
		local picked = Glow.pick(dist, order)
		t.expect(#picked == Glow.MAX and Glow.MAX == 5, "at most the Highlight budget")
		t.expect(picked[1] == "c9" and picked[5] == "c5", "nearest first")
		t.expect(not table.find(picked, "far"), "out of range")
		dist.c8 = dist.c9
		local tie = Glow.pick(dist, order, 2)
		t.expect(tie[1] == "c8" and tie[2] == "c9", "a tie breaks by order")
		t.expect(#Glow.pick(dist, order, 50) == 5, "never past the budget")
		t.expect(#Glow.pick({}, {}) == 0, "nothing near")
	end)

	t.test("both servers publish their ready lists, and mesa chests carry their index", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(
			string.find(
				server,
				'player:SetAttribute("ObbyReady", data and Glow.ready(chestZones',
				1,
				true
			)
		)
		local dune = fs.readFile("templates/simulator/src/server/Dune.luau")
		t.expect(string.find(dune, 'chest.box:SetAttribute("Mesa", i)', 1, true), "indexed")
		t.expect(string.find(dune, '"MesaReady",', 1, true), "MesaReady each poll")
	end)

	t.test("both places mount WorldGlow on FxPool, reading the servers' ready lists", function()
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local dune = string.find(client, "WorldGlow%).mount%(%s*require%(script%.ui%.FxPool%)")
		local main = string.find(client, "require(script.WorldGlow).mount(env.fx)", 1, true)
		t.expect(dune and main and dune < main, "the dune place, then the main one on env.fx")
		local glow = fs.readFile("templates/simulator/src/client/WorldGlow.luau")
		t.expect(string.find(glow, 'fx.lease("highlight")', 1, true), "Highlights come from FxPool")
		t.expect(not string.find(glow, 'Instance.new("Highlight")', 1, true), "never made here")
		for _, read in { '"MesaReady"', '"ObbyReady"', "EventEgg.collection(Config)", "Glow.swap(" } do
			t.expect(string.find(glow, read, 1, true), read)
		end
	end)
end
