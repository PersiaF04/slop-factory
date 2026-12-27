-- World glows (#1143): which critters are rare enough, the ObbyReady list, and the nearest five.
local fs = require("@lune/fs")
local Glow = require("../templates/simulator/src/shared/Glow")

local CONFIG = {
	collection = {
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
	},
}

return function(t)
	t.test("the top two tiers glow, and unknown critters never do", function()
		t.expect(not Glow.rare(CONFIG, "puff") and not Glow.rare(CONFIG, "moth"), "common, rare")
		t.expect(Glow.rare(CONFIG, "ray") and Glow.rare(CONFIG, "comet"), "legendary, mythic")
		t.expect(not Glow.rare(CONFIG, "nobody"), "an unknown id")
		t.expect(not Glow.rare({}, "ray"), "a game with no collection")
		local two = { collection = { rarities = { { name = "A" }, { name = "B" } } } }
		two.collection.collectibles = { { id = "a", rarity = "A" }, { id = "b", rarity = "B" } }
		t.expect(not Glow.rare(two, "a") and Glow.rare(two, "b"), "two tiers: only the top")
	end)

	t.test("ObbyReady lists the zones whose chest pays now, sorted", function()
		local chests = { meadow = 1, cliffs = 2, storm = 3 }
		local ready = Glow.ready(chests, function(zone)
			return zone ~= "cliffs"
		end)
		t.expect(ready == "meadow,storm", ready)
		t.expect(Glow.ready(chests, function()
			return false
		end) == "", "none ready")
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

	t.test("the server names ready obby zones and both places mount the glows on FxPool", function()
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		t.expect(string.find(server, '"ObbyReady",', 1, true), "the server publishes ObbyReady")
		t.expect(string.find(server, "Glow.ready(world.chests", 1, true), "from the chest list")
		local client = fs.readFile("templates/simulator/src/client/init.client.luau")
		local dune = string.find(client, "remotes,%s*true%s*%)")
		local main =
			string.find(client, "require(script.WorldGlow).mount(env.fx, remotes)", 1, true)
		t.expect(dune and main and dune < main, "the dune place, then the main one on env.fx")
		local glow = fs.readFile("templates/simulator/src/client/WorldGlow.luau")
		t.expect(string.find(glow, 'fx.lease("highlight")', 1, true), "Highlights come from FxPool")
		t.expect(not string.find(glow, 'Instance.new("Highlight")', 1, true), "never made here")
	end)
end
