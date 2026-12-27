-- Critter Index (#1177): zone pages, silhouettes and counts.
local Config = require("../games/kite-rush/Config")
local CritterIndex = require("../templates/simulator/src/shared/CritterIndex")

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

	t.test("zone-less critters are the first zone's; entries run common to mythic", function()
		local meadow = page(CritterIndex.pages(Config, {}), "meadow")
		t.expect(meadow.entries[1].id == "puff_sprite", meadow.entries[1].id)
		t.expect(meadow.entries[#meadow.entries].rarity == "Legendary", "rarest last")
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
	end)

	t.test("junk inventory entries are ignored", function()
		local inventory: any = { a = { id = "puff_sprite" }, b = 5, c = { id = 7 } }
		t.expect(CritterIndex.counts(inventory).puff_sprite == 1, "only well-formed items")
	end)
end
