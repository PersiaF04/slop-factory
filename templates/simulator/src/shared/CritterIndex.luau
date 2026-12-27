--!strict
-- Critter Index (#1177): the collection book's pages. One page per zone holds the critters its
-- egg hatches (zone-less critters are the first zone's), rarest last; a Gifts page holds the
-- exclusive critters. Pure, so the client draws the book from the inventory the server syncs.

local CritterIndex = {}

CritterIndex.GIFTS = "gifts"
-- Player-facing strings live here so they can be translated (HardcodedUi, #156).

CritterIndex.TEXT = table.freeze({ gifts = "Gifts" })

export type Entry = {
	id: string,
	name: string,
	rarity: string,
	rank: number, -- the rarity's place in the spec (1 = commonest)
	order: number, -- the critter's place in the spec's collectibles
	found: boolean,
	count: number,
}
export type Page = {
	id: string,
	name: string,
	egg: string?,
	gift: boolean,
	entries: { Entry },
	found: number,
	total: number,
	complete: boolean,
}

-- How many of each critter id the inventory holds.
function CritterIndex.counts(inventory: { [any]: any }?): { [string]: number }
	local counts = {}
	local items: { [any]: any } = inventory or {}
	for _, item in items do
		if type(item) == "table" and type(item.id) == "string" then
			counts[item.id] = (counts[item.id] or 0) + 1
		end
	end
	return counts
end

-- Every page in book order: the zones in spec order, then Gifts when the spec has any.
function CritterIndex.pages(config: any, inventory: { [any]: any }?): { Page }
	local counts, pages, byId, ranks = CritterIndex.counts(inventory), {}, {}, {}
	for i, r in config.collection.rarities do
		ranks[r.name] = i
	end
	for i, zone in config.zones do
		local egg = zone.egg or (if i == 1 then config.egg else nil)
		local page = {
			id = zone.id,
			name = zone.name,
			egg = egg and egg.name,
			gift = false,
			entries = {},
		}
		table.insert(pages, page)
		byId[zone.id] = page
	end
	local gifts =
		{ id = CritterIndex.GIFTS, name = CritterIndex.TEXT.gifts, gift = true, entries = {} }
	for order, pet in config.collection.collectibles do
		local page = if (pet :: any).exclusive
			then gifts
			else byId[(pet :: any).zone or config.zones[1].id]
		if page then
			local n = counts[pet.id] or 0
			table.insert(page.entries, {
				id = pet.id,
				name = pet.name,
				rarity = pet.rarity,
				rank = ranks[pet.rarity] or math.huge,
				order = order,
				found = n > 0,
				count = n,
			})
		end
	end
	if #gifts.entries > 0 then
		table.insert(pages, gifts)
	end
	for _, page in pages do
		table.sort(page.entries, function(a: any, b: any)
			if a.rank ~= b.rank then -- rarity first, then spec order
				return a.rank < b.rank
			end
			return a.order < b.order
		end)
		local found = 0
		for _, entry in page.entries do
			found += if entry.found then 1 else 0
		end
		page.found, page.total = found, #page.entries
		page.complete = page.total > 0 and found == page.total
	end
	return pages :: any
end

return table.freeze(CritterIndex)
