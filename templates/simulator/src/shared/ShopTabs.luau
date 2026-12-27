--!strict
-- Shop tabs (#1176, part of the #1175 UI upgrade): which tab a Shop row lives on, the state of
-- an item card (owned, locked, affordable or short), its price-tag text, the count of things to
-- buy per tab, and where a released scroll snaps. Pure, so Lune specs pin it; client/ui/ShopPanel
-- only draws it, and the server still decides every purchase.
--
--   local ShopTabs = require(ReplicatedStorage.Simulator.ShopTabs)
--   local card = { cost = zone.cost, have = balance, owned = unlocked, needs = zone.rebirths, rebirths = n }
--   ShopTabs.state(card)                     -- "locked": 100 rebirths needed, 12 done
--   ShopTabs.tag(card, Rules.abbreviate)     -- "Rebirth 100"
--   ShopTabs.snap(scroll.CanvasPosition.Y, rowTops, maxY)

local ShopTabs = {}

ShopTabs.TABS = table.freeze({ "upgrades", "eggs", "zones", "boosts" })

-- Player-facing text, one table so it can be translated (#156).
ShopTabs.TEXT = table.freeze({
	tabs = table.freeze({
		upgrades = "Upgrades",
		eggs = "Eggs",
		zones = "Zones",
		boosts = "Boosts",
	}),
	need = "Need %s",
	owned = "Owned",
	rebirths = "Rebirth %d",
})

-- What a Shop row sells -> the tab it lives on.
ShopTabs.KIND = table.freeze({
	upgrade = "upgrades",
	egg = "eggs",
	odds = "eggs",
	zone = "zones",
	warp = "boosts",
	pass = "boosts",
	kite = "boosts",
	workshop = "boosts",
})

export type State = "owned" | "locked" | "affordable" | "short"
export type Card = {
	cost: number,
	have: number,
	owned: boolean?, -- an unlocked zone, a bought kite
	needs: number?, -- rebirths the server wants first (a deep zone)
	rebirths: number?, -- rebirths done
}

function ShopTabs.tabOf(kind: string): string
	return assert((ShopTabs.KIND :: any)[kind], `ShopTabs: no tab for {kind}`)
end

function ShopTabs.state(card: Card): State
	if card.owned then
		return "owned"
	elseif (card.needs or 0) > (card.rebirths or 0) then
		return "locked"
	end
	return if card.have >= card.cost then "affordable" else "short"
end

-- The price-tag text: the price, how much more, what unlocks it, or `owned` (default "Owned").
function ShopTabs.tag(card: Card, abbreviate: (number) -> string, owned: string?): string
	local state = ShopTabs.state(card)
	if state == "owned" then
		return owned or ShopTabs.TEXT.owned
	elseif state == "locked" then
		return string.format(ShopTabs.TEXT.rebirths, card.needs :: number)
	elseif state == "short" then
		return string.format(ShopTabs.TEXT.need, abbreviate(card.cost - card.have))
	end
	return abbreviate(card.cost)
end

-- How close a short card is, 0..1, for the save-up strip under its tag.
function ShopTabs.progress(card: Card): number
	if card.cost <= 0 then
		return 1
	end
	return math.clamp(card.have / card.cost, 0, 1)
end

-- Affordable cards per tab, for the tab badges: { [tab] = n }, every tab listed.
function ShopTabs.badges(cards: { { tab: string, state: State } }): { [string]: number }
	local out = {}
	for _, tab in ShopTabs.TABS do
		out[tab] = 0
	end
	for _, c in cards do
		if c.state == "affordable" then
			out[c.tab] += 1
		end
	end
	return out
end

-- Where a released scroll settles: the nearest row top (canvas px, ascending), never past `max`.
-- At the very bottom it stays put, so the last rows can always be read.
function ShopTabs.snap(offset: number, tops: { number }, max: number): number
	max = math.max(max, 0)
	if offset >= max - 1 then
		return max
	end
	local best, gap = 0, math.huge
	for _, top in tops do
		local d = math.abs(top - offset)
		if d < gap then
			best, gap = top, d
		end
	end
	return math.clamp(best, 0, max)
end

return table.freeze(ShopTabs)
