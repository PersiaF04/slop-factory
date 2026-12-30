--!strict
-- Robux store page (#1184, part of #1175): the game's EXISTING passes and developer products
-- on three shelves, each with a paper-craft emblem key, a benefit line, a term line and a
-- featured hero. Pure, so Lune specs pin it; StorePage builds the instances. It never makes
-- a product: it reads Config.monetization, and the server grants every purchase.

local Rules = require("./Rules")

local Store = {}

-- Player-facing text, one table so it can be translated (#156).
Store.TEXT = {
	title = "Robux Store",
	featured = "Featured",
	shelves = { passes = "Forever Perks", boosts = "Boosts", packs = "Packs" },
	owned = "Owned",
	bestValue = "Best Value",
	soon = "Soon",
	price = "R$ %d",
	buy = "Buy",
	passes = "Yours forever",
	boosts = "Starts right away",
	packs = "Delivered instantly",
}
Store.SHELVES = { "passes", "boosts", "packs" }

export type Entry = {
	key: number, -- spot in Config.monetization (passes first); unique even for id-0 items
	kind: "pass" | "product",
	id: number, -- 0 while pending creation on Roblox: shows Soon, never prompts
	live: boolean,
	name: string,
	price: number?,
	line: string, -- what it does (Rules.shopLine)
	term: string, -- how long it lasts
	shelf: string,
	emblem: string, -- StoreArt's drawing
	item: any, -- the Config entry, for Rules.shopShows
}

-- Perk key -> emblem, in priority order (VIP's bonus + luck is checked first).
local PERKS = "bonus=breeze luck=luck autoTrain=auto slots=slots fastHatch=hatch autoHatch=hatch "
	.. "tripleHatch=hatch rebirthGain=rebirth warp=warp eventCurrency=static cosmetic=trail"
local ACTIONS = { crate = "crate", extraSpin = "spin", raidRevive = "revive" }

-- The emblem a pass or product is drawn with.
function Store.emblem(config: any, item: any): string
	local perk, grant = item.perk or {}, item.grant or {}
	if perk.bonus and perk.luck then
		return "vip"
	end
	for key, emblem in string.gmatch(PERKS, "(%a+)=(%a+)") do
		if perk[key] then
			return emblem :: string
		end
	end
	if grant.currency then
		return if grant.currency == (config.event or {}).currency then "static" else "gems"
	elseif grant.action == "boost" then
		return if grant.boost == "luck" then "luck" else "breeze"
	end
	return ACTIONS[grant.action] or "skip"
end

-- Every pass and product as an Entry, in spec order (passes first).
function Store.entries(config: any): { Entry }
	local out, m = {}, config.monetization or {}
	for _, group in { { m.passes or {}, true }, { m.products or {}, false } } do
		for _, item in group[1] do
			local isPass, id = group[2], item.id or 0
			local boost = (item.grant or {}).action == "boost"
			local shelf = if isPass then "passes" elseif boost then "boosts" else "packs"
			local e: Entry = {
				key = #out + 1,
				kind = if isPass then "pass" else "product",
				id = id,
				live = id > 0,
				name = item.name,
				price = item.price,
				line = Rules.shopLine(config, item),
				term = Store.TEXT[shelf],
				shelf = shelf,
				emblem = Store.emblem(config, item),
				item = item,
			}
			table.insert(out, e)
		end
	end
	return out
end

-- The shelves in SHELVES order, live items cheapest first (spec order breaks ties) and
-- pending ones last. Empty shelves are left out.
function Store.shelves(config: any): { { id: string, title: string, entries: { Entry } } }
	local by: { [string]: { Entry } } = {}
	for _, e in Store.entries(config) do
		by[e.shelf] = by[e.shelf] or {}
		table.insert(by[e.shelf], e)
	end
	local out = {}
	for _, id in Store.SHELVES do
		local list = by[id]
		if list then
			table.sort(list, function(a, b)
				local pa, pb =
					if a.live then a.price or 0 else math.huge,
					if b.live then b.price or 0 else math.huge
				return if pa ~= pb then pa < pb else a.key < b.key
			end)
			table.insert(out, { id = id, title = Store.TEXT.shelves[id], entries = list })
		end
	end
	return out
end

-- The hero banner's pass: the priciest live pass the player doesn't own (spec order breaks
-- ties), or nil once they own every one. `owned` maps pass id -> true.
function Store.hero(config: any, owned: { [number]: boolean }): Entry?
	-- One fallback for both sides, so two unpriced passes tie and the first in spec order stays.
	local best: Entry?, bestPrice = nil, -1
	for _, e in Store.entries(config) do
		if e.kind == "pass" and e.live and not owned[e.id] and (e.price or 0) > bestPrice then
			best, bestPrice = e, e.price or 0
		end
	end
	return best
end

-- The pack the Best Value ribbon marks (#1756): a config-flagged pack (`bestValue = true`)
-- first, else the live currency pack paying most per Robux. `nil` when none qualifies.
function Store.bestValue(config: any): Entry?
	local best: Entry?, bestRate = nil, 0
	for _, e in Store.entries(config) do
		if e.shelf ~= "packs" then
			continue
		elseif (e.item or {}).bestValue then
			return e
		end
		local rate = if e.live and (e.price or 0) > 0
			then ((e.item.grant or {}).amount or 0) / (e.price or 1)
			else 0
		if rate > bestRate then
			best, bestRate = e, rate
		end
	end
	return best
end

-- The buy button's text: Owned, Soon (pending), or the Robux price.
function Store.priceText(e: Entry, owned: boolean?): string
	if e.kind == "pass" and owned then
		return Store.TEXT.owned
	elseif not e.live then
		return Store.TEXT.soon
	end
	return if e.price then string.format(Store.TEXT.price, e.price) else Store.TEXT.buy
end

-- Whether tapping the card opens Roblox's purchase prompt (never for owned or pending).
function Store.canPrompt(e: Entry, owned: boolean?): boolean
	return e.live and not (e.kind == "pass" and owned)
end

return table.freeze(Store)
