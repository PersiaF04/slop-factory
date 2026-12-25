-- Distinctness gate: no two games in games/ may be near-duplicates (docs/decisions.md).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Distinct = require("../tools/factory/distinct")

local function load(slug: string): any
	return serde.decode("yaml", fs.readFile(`games/{slug}/spec.yaml`))
end

local function games(): { [string]: any }
	local all = {}
	for _, slug in fs.readDir("games") do
		if not fs.isFile(`games/{slug}/spec.yaml`) then
			continue -- e.g. games/_drafts
		end
		all[slug] = load(slug)
	end
	return all
end

return function(t)
	t.test("every game in games/ is distinct from every other", function()
		local errors = Distinct.check(games())
		t.expect(#errors == 0, table.concat(errors, "\n"))
	end)

	t.test("a renamed copy fails and names the game to extend", function()
		local all = games()
		local copy = load("kite-rush")
		copy.name, copy.slug, copy.theme.primary = "Sky Dash", "sky-dash", "#000000"
		copy.uniqueMechanic = "Train sky power to fly kites up storm zones and hatch critters"
		all["sky-dash"] = copy
		local errors = Distinct.check(all)
		t.expect(#errors == 1 and string.find(errors[1], "a mode of kite-rush", 1, true), errors[1])
	end)

	t.test("a reskin that renames everything but keeps the loop numbers fails", function()
		local text = fs.readFile("games/kite-rush/spec.yaml")
		for from, to in { Breeze = "Sparks", Gems = "Shards", Kite = "Volt", kite = "volt" } do
			text = string.gsub(text, from, to)
		end
		local reskin = serde.decode("yaml", text)
		for index, item in reskin.collection.collectibles do
			item.id, item.name = `bolt{index}`, `Bolt {index}`
		end
		t.expect(Distinct.score(reskin, load("kite-rush")) >= Distinct.LIMIT)
	end)

	t.test("a genuinely different game on the same template passes", function()
		local other = load("kite-rush")
		other.name, other.slug, other.theme = "Reef Dive", "reef-dive", { primary = "#0b7285" }
		other.uniqueMechanic = "Hold your breath to dive deeper reefs and net glowing fish"
		other.currencies = { "Pearls" }
		other.train = { currency = "Pearls", base = 3, cooldown = 0.5 }
		other.zones = { { id = "shallows", name = "Shallows", cost = 0, bonus = 0 } }
		other.rebirth = { currency = "Pearls", baseCost = 40000, growth = 2.2, bonusPerRebirth = 1 }
		other.collection.collectibles = { { id = "minnow", name = "Minnow", rarity = "Common" } }
		other.egg = { name = "Clam", currency = "Pearls", cost = 120 }
		other.upgrade = { name = "Longer Snorkel", cost = 60, growth = 1.5, bonus = 0.5 }
		other.inventory = { capacity = 30, slots = 4 }
		other.monetization = { products = {}, passes = {} }
		other.badges =
			{ { id = "deepDiver", name = "Deep Diver", description = "Dive deep", on = "finish" } }
		other.social = nil -- its own game, not kite-rush's social numbers
		t.expect(Distinct.score(other, load("kite-rush")) < Distinct.LIMIT / 2)
	end)
end
