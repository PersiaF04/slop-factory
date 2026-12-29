-- Distinctness gate: no two games in games/ may be near-duplicates (docs/decisions.md).
local fs = require("@lune/fs")
local process = require("@lune/process")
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
		copy.assets = nil -- its own uploads, so only the loop copy is reported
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
		other.quests = nil -- nor its quest pools
		other.event = nil -- nor its weekend event
		other.events = nil -- nor its place events (#1017)
		other.atlas = nil -- nor its Sky Atlas episodes (#1756)
		t.expect(Distinct.score(other, load("kite-rush")) < Distinct.LIMIT / 2)
	end)

	t.test("a near-identical title fails on its own, even with a new loop", function()
		local all = { ["kite-rush"] = load("kite-rush"), ["moss-mill"] = load("moss-mill") }
		all["moss-mill"].name = "Kite Rush Mill"
		local errors = Distinct.check(all)
		t.expect(
			#errors == 1 and string.find(errors[1], "title 66% like kite-rush's", 1, true),
			errors[1]
		)
	end)

	t.test("a shared asset set fails on its own", function()
		local a, b = load("kite-rush"), load("moss-mill")
		a.assets = { icon = "rbxassetid://1", music = "rbxassetid://2" }
		b.assets = { icon = "rbxassetid://1", music = "rbxassetid://2", sfx = "rbxassetid://3" }
		local errors = Distinct.check({ a = a, b = b })
		t.expect(
			#errors == 1 and string.find(errors[1], "assets 66% shared with a", 1, true),
			errors[1]
		)
		t.expect(Distinct.parts(a, load("moss-mill")).assets == nil, "no assets on one side: n/a")
	end)

	t.test("the report lists every pair, most alike first, with each part", function()
		local all = games()
		local lines = Distinct.report(all)
		local n = 0
		for _ in all do
			n += 1
		end
		t.expect(#lines == n * (n - 1) / 2, `{#lines} pairs for {n} games`)
		t.expect(
			string.match(
				lines[1],
				"^[%w-]+ ~ [%w-]+: %d+%% %(loop %d+%%, words %d+%%, title %d+%%, assets n/a%)$"
			),
			lines[1]
		)
		local first = tonumber(string.match(lines[1], ": (%d+)%%"))
		local last = tonumber(string.match(lines[#lines], ": (%d+)%%"))
		t.expect(first >= last and first < Distinct.LIMIT * 100, lines[1])
		local cli = process.spawn("lune", { "run", "tools/factory", "distinct" })
		t.expect(
			cli.code == 0 and string.find(cli.stdout, lines[1], 1, true),
			cli.stdout .. cli.stderr
		)
	end)
end
