--!strict
-- ZoneGen (#1756): the endless sky past the spec's zones. Zone n > #config.zones is made from n
-- alone: a spec biome tinted by another, a name from word tables, a price on the spec's own
-- curve (its growth easing off so zone MAX lands on CAP), and a bonus and rebirth gate on the
-- spec's last ratios to price. Every fifth zone is a landmark. Pure and deterministic.
local ZonePath = require("./ZonePath")

local ZoneGen = {}

ZoneGen.MAX = 10000 -- the deepest zone a remote may name; the curve reaches CAP here
ZoneGen.CAP = 1e300 -- prices stay finite doubles, shown by Rules.abbreviate
ZoneGen.EPISODE = 5 -- every fifth zone is a landmark island

-- Player-facing words (the HardcodedUi gate): a name is "<Adjective> <Place>", a landmark
-- "The <Adjective> <Wonder>", and a numeral once every pairing has been used.
-- Words are split on single spaces.
ZoneGen.TEXT = table.freeze({
	adjectives = "Gilded Hushed Tumbling Velvet Amber Silver Crimson Drifting Lantern Paper Copper"
		.. " Whistling Sunlit Moonlit Frosted Honeyed Painted Spiral Hollow Woven Glass Thistle"
		.. " Cobalt Saffron",
	places = "Updraft Thermals Shoals Reaches Hollows Spires Terraces Gyre Drifts Eddies Shelves"
		.. " Meadows Steppes Lagoon Isles Rookery Orchard Expanse Crossing Highlands Cascade"
		.. " Tradewinds Lull Rise",
	wonders = "Citadel Colossus Throne Bastion Maelstrom Monolith Crown Titan Behemoth Lighthouse",
	named = "%s %s",
	landmark = "The %s %s",
	lap = "%s %s",
})

local ROMAN = { 1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1 }
local NUMERAL = string.split("M CM D CD C XC L XL X IX V IV I", " ")
local T = ZoneGen.TEXT
local ADJECTIVES, PLACES, WONDERS =
	string.split(T.adjectives, " "), string.split(T.places, " "), string.split(T.wonders, " ")
function ZoneGen.roman(n: number): string
	local out = ""
	for i, value in ROMAN do
		while n >= value do
			out, n = out .. NUMERAL[i], n - value
		end
	end
	return out
end

export type Zone = {
	id: string,
	n: number,
	name: string,
	cost: number,
	bonus: number,
	rebirths: number,
	biome: string, -- the spec zone whose ground, scenery and egg it wears
	tint: string, -- the spec zone whose colours it mixes in
	landmark: boolean,
	x: number, -- the island's centre (shared/ZonePath)
	y: number,
	z: number,
	waystations: { ZonePath.Spot }, -- islets from the zone before
}

-- Spec ids to zone numbers, and the fitted curve, memoized per zones table: both used to
-- rescan config.zones on every call (Rules.zone/isUnlocked sit in per-zone loops). Weak
-- keys let the cache die with its table; the count guard rebuilds when a caller appends
-- zones in place (the idiom from tools/factory/ipguard.luau's blocklist memo).
type Cache = { count: number, numbers: { [string]: number }, curve: any? }
local memo = setmetatable({} :: { [{ any }]: Cache }, { __mode = "k" })

local function cached(zones: { any }): Cache
	local entry = memo[zones]
	if entry == nil or entry.count ~= #zones then
		local numbers = {}
		for index, zone in zones do
			numbers[zone.id] = numbers[zone.id] or index -- the first id wins, as the scan did
		end
		entry = { count = #zones, numbers = numbers }
		memo[zones] = entry
	end
	return entry
end

-- The spec's curve, fitted from its last two zones: the price's per-zone growth (decades),
-- the bonus's elasticity to price and rebirths per decade of price.
local function fit(config: any): any
	local entry = cached(config.zones)
	if entry.curve then
		return entry.curve
	end
	local zones = config.zones
	local last, prev = zones[#zones], zones[math.max(#zones - 1, 1)]
	local top = math.log10(math.max(last.cost, 1))
	local slope = math.max(top - math.log10(math.max(prev.cost, 1)), 0.1)
	local bonus = math.max(last.bonus or 0, 1)
	local elastic = math.clamp(math.log10(bonus / math.max(prev.bonus or 0, 1)) / slope, 0.05, 1)
	local perDecade = math.max(((last.rebirths or 0) - (prev.rebirths or 0)) / slope, 0)
	-- The bend T: price decades top + slope * T * ln(1 + k / T) reach CAP at k = MAX - #zones.
	local k, want = ZoneGen.MAX - #zones, (math.log10(ZoneGen.CAP) - top) / slope
	local lo, hi = 1e-3, 1e7
	for _ = 1, 80 do
		local mid = math.sqrt(lo * hi)
		if mid * math.log(1 + k / mid) < want then
			lo = mid
		else
			hi = mid
		end
	end
	local paid = {} -- the biomes to cycle: every paid spec zone
	for _, zone in zones do
		if (zone.cost or 0) > 0 then
			table.insert(paid, zone.id)
		end
	end
	local base = { count = #zones, top = top, slope = slope, bend = lo, bonus = bonus }
	base.elastic, base.rebirths, base.perDecade = elastic, last.rebirths or 0, perDecade
	base.paid = if #paid > 0 then paid else { zones[1].id }
	entry.curve = base
	return base
end

function ZoneGen.id(n: number): string
	return `z{n}`
end

-- A zone's number: a spec zone's index, or a generated id's n (past the spec, up to MAX).
function ZoneGen.number(config: any, id: string?): number?
	local numbers = cached(config.zones).numbers
	if id and numbers[id] then
		return numbers[id]
	end
	local n = tonumber(id and string.match(id, "^z(%d+)$"))
	return if n and n > #config.zones and n <= ZoneGen.MAX then n else nil
end

local function name(f: any, n: number, landmark: boolean): string
	local words, nouns = ADJECTIVES, if landmark then WONDERS else PLACES
	local i = if landmark then n // ZoneGen.EPISODE else n - f.count - 1
	local pairs_ = #words * #nouns
	local j, lap = i % pairs_, i // pairs_
	local a = j % #words
	local b = (j // #words + a * 5) % #nouns
	local text = string.format(if landmark then T.landmark else T.named, words[a + 1], nouns[b + 1])
	return if lap > 0 then string.format(T.lap, text, ZoneGen.roman(lap + 1)) else text
end

-- Generated zone n (nil at or before the spec's last zone). Never errors for any n.
function ZoneGen.zone(config: any, n: number): Zone?
	local f = fit(config)
	if n <= f.count or n ~= math.floor(n) then
		return nil
	end
	local k = n - f.count
	local decades = math.min(f.top + f.slope * f.bend * math.log(1 + k / f.bend), 300)
	local unit = 10 ^ (math.floor(decades) - 3)
	local cost = math.min(math.floor(10 ^ decades / unit) * unit, ZoneGen.CAP)
	local landmark = n % ZoneGen.EPISODE == 0
	local at, paid = ZonePath.at(k, landmark), f.paid
	local biome, t = (k - 1) % #paid + 1, (k * 5 + k // #paid) % #paid + 1
	t = if t == biome then t % #paid + 1 else t -- a remix: never tinted by itself
	return table.freeze({
		id = ZoneGen.id(n),
		n = n,
		name = name(f, n, landmark),
		cost = cost,
		bonus = math.floor(f.bonus * 10 ^ (f.elastic * (decades - f.top))),
		rebirths = math.floor(f.rebirths + f.perDecade * (decades - f.top)),
		biome = paid[biome],
		tint = paid[t],
		landmark = landmark,
		x = at.x,
		y = at.y,
		z = at.z,
		waystations = ZonePath.waystations(k, landmark, (n - 1) % ZoneGen.EPISODE == 0),
	})
end

return table.freeze(ZoneGen)
