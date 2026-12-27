-- Critter Index (#1177): zone pages, silhouettes, counts and the server-paid completion bonus.
local Config = require("../games/kite-rush/Config")
local fs = require("@lune/fs")
local CritterIndex = require("../templates/simulator/src/shared/CritterIndex")
local Rules = require("../templates/simulator/src/shared/Rules")

local function held(ids: { string }): { any }
	local inventory = {}
	for i, id in ids do
		inventory[`u{i}`] = { id = id }
	end
	return inventory
end

local function page(pages: { any }, id: string): any
	for _, p in pages do
		if p.id == id then
			return p
		end
	end
	return nil
end

return function(t)
	t.test("one page per zone in spec order, then Gifts; every critter on exactly one", function()
		local pages, seen = CritterIndex.pages(Config, {}), {}
		for i, zone in Config.zones do
			t.expect(pages[i].id == zone.id and pages[i].name == zone.name, zone.id)
			t.expect(pages[i].total > 0, `{zone.id} has critters`)
			t.expect(pages[i].egg ~= nil, `{zone.id} names its egg`)
		end
		local gifts = pages[#pages]
		t.expect(gifts.gift and gifts.id == CritterIndex.GIFTS, "Gifts is the last page")
		for _, p in pages do
			for _, entry in p.entries do
				t.expect(not seen[entry.id], `{entry.id} twice`)
				seen[entry.id] = true
				t.expect(not entry.found and entry.count == 0, "a fresh save sees silhouettes")
			end
		end
		t.expect(#pages == #Config.zones + 1, "zones plus Gifts")
		for _, pet in Config.collection.collectibles do
			t.expect(seen[pet.id], `{pet.id} is in the book`)
		end
	end)

	t.test("zone-less critters are the first zone's; entries run common to impossible", function()
		local meadow = page(CritterIndex.pages(Config, {}), "meadow")
		t.expect(meadow.entries[1].id == "puff_sprite", meadow.entries[1].id)
		-- The global million (#888) is zone-less: the meadow page's lone rarest entry.
		local last = meadow.entries[#meadow.entries]
		t.expect(last.id == "million_feather" and last.rarity == "Impossible", last.id)
		local reef = page(CritterIndex.pages(Config, {}), "reef")
		t.expect(reef.entries[#reef.entries].id == "tidebloom_whale", "the Mythic closes the page")
	end)

	t.test("exclusives sit on Gifts only; every other critter on its own zone's page", function()
		local first = Config.zones[1].id
		for _, p in CritterIndex.pages(Config, {}) do
			for _, entry in p.entries do
				local pet: any
				for _, c in Config.collection.collectibles do
					pet = if c.id == entry.id then c else pet
				end
				local want = if pet.exclusive then CritterIndex.GIFTS else pet.zone or first
				t.expect(p.id == want, `{entry.id} on {p.id}, wants {want}`)
			end
		end
	end)

	t.test("rarity and spec order are separate keys, however long the collection", function()
		local pets = { { id = "rare", name = "Rare One", rarity = "Rare" } }
		for i = 2, 1002 do
			table.insert(pets, { id = `filler{i}`, name = "Filler", rarity = "Rare", zone = "far" })
		end
		table.insert(pets, { id = "common", name = "Common One", rarity = "Common" })
		local config = {
			zones = { { id = "near", name = "Near" }, { id = "far", name = "Far" } },
			egg = { name = "Egg" },
			collection = {
				rarities = { { name = "Common" }, { name = "Rare" } },
				collectibles = pets,
			},
		}
		local near = CritterIndex.pages(config, {})[1]
		t.expect(
			near.entries[1].id == "common" and near.entries[2].id == "rare",
			near.entries[1].id
		)
	end)

	t.test("counts, found and completion follow the inventory", function()
		local cliffs = { "pebble_puffin", "draft_gecko", "ridge_hawklet", "squall_lynx" }
		local ids = table.clone(cliffs)
		table.insert(ids, "pebble_puffin")
		local p = page(CritterIndex.pages(Config, held(ids)), "cliffs")
		t.expect(p.found == 4 and p.total == 4 and p.complete, `{p.found}/{p.total}`)
		t.expect(p.entries[1].count == 2, "duplicates count")
		local partial = page(CritterIndex.pages(Config, held({ "draft_gecko" })), "cliffs")
		t.expect(partial.found == 1 and not partial.complete, "one of four")
		t.expect(CritterIndex.complete(Config, held(cliffs)) == 1, "one zone page complete")
		t.expect(CritterIndex.complete(Config, held({ "draft_gecko" })) == 0, "none")
	end)

	t.test("the fast count agrees with the pages", function()
		local ids = {}
		for i, pet in Config.collection.collectibles do
			if i % 3 ~= 0 then
				table.insert(ids, pet.id)
			end
		end
		for _, inventory in { held(ids), held({ "puff_sprite", "leaf_glider" }), {} } do
			local slow = 0
			for _, p in CritterIndex.pages(Config, inventory) do
				slow += if p.complete and not p.gift then 1 else 0
			end
			t.expect(CritterIndex.complete(Config, inventory) == slow, `{slow}`)
		end
	end)

	t.test("gifts never pay the zone bonus; the server stacks it in the Index group", function()
		local data = Rules.defaults(Config)
		data.inventory = held({ "giftwrap_gecko", "sunday_sunkite" })
		t.expect(page(CritterIndex.pages(Config, data.inventory), "gifts").complete, "gifts full")
		t.expect(CritterIndex.bonus(Config, data) == 0, "a full Gifts page pays nothing")
		data.inventory = held({ "pebble_puffin", "draft_gecko", "ridge_hawklet", "squall_lynx" })
		local stack = Rules.stack(Config, data, {}, 0)
		t.expect(stack.index[2] == CritterIndex.ZONE_BONUS, `got {stack.index[2]}`)
		t.expect(Rules.indexZones(Config, data) == 1, "the analytics count")
		t.expect(CritterIndex.bonusText(Config) == "+10% Breeze", CritterIndex.bonusText(Config))
	end)

	t.test("the header's totals add up every page, Gifts included", function()
		local empty = CritterIndex.pages(Config, {})
		local found, total = CritterIndex.totals(empty)
		t.expect(found == 0 and total == #Config.collection.collectibles, `{found}/{total}`)
		local first = Config.collection.collectibles[1].id
		found = CritterIndex.totals(CritterIndex.pages(Config, held({ first, first })))
		t.expect(found == 1, "a duplicate counts once")
	end)

	t.test("junk inventory entries are ignored", function()
		local inventory: any = { a = { id = "puff_sprite" }, b = 5, c = { id = 7 } }
		t.expect(CritterIndex.counts(inventory).puff_sprite == 1, "only well-formed items")
	end)

	t.test("a hatch logs IndexZoneComplete only when it fills a zone page", function()
		local data = Rules.defaults(Config)
		data.inventory = held({ "pebble_puffin", "draft_gecko", "ridge_hawklet" })
		local before = Rules.indexZones(Config, data)
		data.inventory.u4 = { id = "pebble_puffin" } -- a duplicate fills nothing
		t.expect(Rules.indexZones(Config, data) == before, "no new page, no event")
		data.inventory.u5 = { id = "squall_lynx" } -- the last Windy Cliffs critter
		t.expect(Rules.indexZones(Config, data) == before + 1, "the page fills")
		local server = fs.readFile("templates/simulator/src/server/init.server.luau")
		local function at(s: string, from: number?): number
			return string.find(server, s, from or 1, true) or math.huge
		end
		local count, hatch =
			at("local zonesBefore = Rules.indexZones(Config, data)"), at("Rules.hatch(")
		local branch = at("elseif hatched then", hatch)
		local log = at('analytics.custom(player, "IndexZoneComplete", zones)', branch)
		t.expect(count < hatch and hatch < branch, "counted before the hatch is tried")
		t.expect(at("if zones > zonesBefore then", branch) < log, "only when the count grew")
		t.expect(log < at("return hatched ~= nil", branch), "only in the granted-hatch branch")
	end)
end
