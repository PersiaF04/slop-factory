--!strict
-- Critter Index (#1177): the collection book's pages. One page per zone holds the critters its
-- egg hatches (zone-less critters are the first zone's), rarest last; a Gifts page holds the
-- exclusive critters. Pure, so the client draws the book from it and the server pays the
-- completion bonus from the same rule: every complete zone page adds ZONE_BONUS to the Index
-- multiplier group (Rules.stack), so a reward chip never shows what the server did not decide.
--
--   for _, page in CritterIndex.pages(Config, inventory) do
--       print(page.name, page.found, page.total, page.complete)
--   end

local CritterIndex = {}

CritterIndex.ZONE_BONUS = 0.1
CritterIndex.GIFTS = "gifts"

-- Player-facing strings live here so they can be translated (HardcodedUi, #156).
CritterIndex.TEXT = table.freeze({
	title = "Critter Index",
	open = "Index",
	gifts = "Gifts",
	count = "%d/%d",
	collected = "%d/%d found",
	bonus = "+%d%% %s",
	done = "Complete",
	unknown = "???",
	owned = "Owned x%d",
	hatchFrom = "Hatch it from the %s",
	gift = "A gift from streaks and playtime",
	back = "Back",
})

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

local function rankOf(config: any, rarity: string): number
	for i, r in config.collection.rarities do
		if r.name == rarity then
			return i
		end
	end
	return #config.collection.rarities + 1
end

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
	local counts, pages, byId = CritterIndex.counts(inventory), {}, {}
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
				rank = rankOf(config, pet.rarity),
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

-- The book's header: the whole collection's found/total over every page (Gifts included), its
-- chip text, the bar's fill fraction, and whether everything is found (the bar turns green).
export type Header = { found: number, total: number, text: string, fill: number, done: boolean }

function CritterIndex.header(pages: { Page }): Header
	local found, total = 0, 0
	for _, page in pages do
		found, total = found + page.found, total + page.total
	end
	return {
		found = found,
		total = total,
		text = string.format(CritterIndex.TEXT.collected, found, total),
		fill = found / math.max(1, total),
		done = total > 0 and found >= total,
	}
end

-- Complete zone pages (Gifts never counts: a gift is not a hatch goal). No sort or tables per
-- entry: Rules.stack runs this on every server multiplier read.
function CritterIndex.complete(config: any, inventory: { [any]: any }?): number
	local counts = CritterIndex.counts(inventory)
	if next(counts) == nil then
		return 0 -- nothing held: found is 0 everywhere, so no page can be complete
	end
	local total, found = {}, {}
	for _, zone in config.zones do
		total[zone.id], found[zone.id] = 0, 0
	end
	for _, pet in config.collection.collectibles do
		local zone = (pet :: any).zone or config.zones[1].id
		if not (pet :: any).exclusive and total[zone] then
			total[zone] += 1
			found[zone] += if counts[pet.id] then 1 else 0
		end
	end
	local n = 0
	for zone, t in total do
		n += if t > 0 and found[zone] == t then 1 else 0
	end
	return n
end

-- The Index multiplier group's share from complete zone pages.
function CritterIndex.bonus(config: any, data: any): number
	return CritterIndex.complete(config, data and data.inventory) * CritterIndex.ZONE_BONUS
end

-- The reward chip's line, e.g. "+10% Breeze".
function CritterIndex.bonusText(config: any): string
	return string.format(
		CritterIndex.TEXT.bonus,
		CritterIndex.ZONE_BONUS * 100,
		config.train.currency
	)
end

return table.freeze(CritterIndex)
