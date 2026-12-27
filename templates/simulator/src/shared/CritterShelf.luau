--!strict
-- CritterShelf (#1209, part of #1175): the pure rules behind the critter inventory's tools.
-- Equip Best, the lock on a favourite, multi-select release, sort and filter by power,
-- rarity and zone, and the capacity bar. The server runs best/releasable on the save to
-- decide; the client runs view/capacity on the synced copy only to draw.
--
--   local uids = CritterShelf.best(Config, data.inventory, slots, held, Rules.pet)
--   local gone = CritterShelf.releasable(data.inventory, { "i3", "i9" }, held)
--   for _, row in CritterShelf.view(Config, items, { sort = "power" }, Rules.pet) do ... end

local Fuse = require("./Fuse")
local Enchant = require("./Enchant")

local CritterShelf = {}

-- Uids one Release call may carry: the remote's fixed argument list.
CritterShelf.BATCH = 12
CritterShelf.SORTS = table.freeze({ "power", "rarity", "zone" })

-- Player-facing strings live here so they can be translated (HardcodedUi, #156).
CritterShelf.TEXT = table.freeze({
	equipBest = "Equip Best",
	select = "Select",
	done = "Done",
	release = "Release %d",
	confirm = "Release %d critters for good?",
	yes = "Release",
	no = "Keep",
	lock = "Lock",
	unlock = "Unlock",
	allRarities = "All rarities",
	allZones = "All zones",
	capacity = "%d/%d",
	sort = table.freeze({ power = "Power", rarity = "Rarity", zone = "Zone" }),
})

-- The capacity bar's Theme token: calm, then warm near the top, then full.
CritterShelf.TONES = table.freeze({
	{ at = 0, tone = "buy" },
	{ at = 0.8, tone = "accent" },
	{ at = 1, tone = "close" },
})

export type Row = {
	uid: string,
	item: any,
	power: number,
	rank: number,
	rarity: string?,
	zone: string,
}

-- A save item's power, as Rules.petBonuses counts it: its own or its critter's bonus, times
-- a fused form's power, plus an enchant's bonus.
function CritterShelf.power(config: any, item: any, pet: any): number
	local bonus = item.power or (pet and pet.bonus) or 0
	if item.form and config.fuse then
		bonus = Fuse.power(config.fuse, item.form, bonus)
	end
	if item.enchant and config.enchant then
		bonus += Enchant.bonus(config.enchant, item.enchant)
	end
	return bonus
end

-- "i12" -> 12, so ties fall back to hatch order and never to table order.
local function serial(uid: string): number
	return tonumber(string.match(uid, "%d+") or "") or math.huge
end

local function rankOf(config: any, rarity: string?): number
	for i, r in config.collection.rarities do
		if r.name == rarity then
			return i
		end
	end
	return 0
end

local function rows(config: any, items: any, petOf: (any, string) -> any): { Row }
	local list = {}
	for uid, item in items or {} do
		if type(uid) == "string" and type(item) == "table" and type(item.id) == "string" then
			local pet = petOf(config, item.id)
			table.insert(list, {
				uid = uid,
				item = item,
				power = CritterShelf.power(config, item, pet),
				rank = rankOf(config, pet and pet.rarity),
				rarity = pet and pet.rarity,
				zone = (pet and pet.zone) or config.zones[1].id,
			})
		end
	end
	return list
end

local function byPower(a: Row, b: Row): boolean
	if a.power ~= b.power then
		return a.power > b.power
	end
	if a.rank ~= b.rank then
		return a.rank > b.rank
	end
	return serial(a.uid) < serial(b.uid)
end

-- Up to `slots` uids, the strongest first; `held` (an open trade's escrow) is never picked.
function CritterShelf.best(
	config: any,
	items: any,
	slots: number,
	held: (string) -> boolean,
	petOf: (any, string) -> any
): { string }
	local list = rows(config, items, petOf)
	table.sort(list, byPower)
	local picked = {}
	for _, row in list do
		if #picked >= slots then
			break
		end
		if not held(row.uid) then
			table.insert(picked, row.uid)
		end
	end
	return picked
end

-- The uids of `uids` that may go: owned, distinct, not equipped, locked or `held`. At most
-- BATCH, so a crafted call can never walk a whole save.
function CritterShelf.releasable(items: any, uids: { any }, held: (string) -> boolean): { string }
	local out, seen = {}, {}
	for i, uid in uids do
		if i > CritterShelf.BATCH then
			break
		end
		local item = type(uid) == "string" and items and items[uid]
		if item and not seen[uid] and not item.equipped and not item.locked and not held(uid) then
			seen[uid] = true
			table.insert(out, uid)
		end
	end
	return out
end

-- The grid's rows: `opts.rarity`/`opts.zone` filter, `opts.sort` orders (power by default),
-- equipped first so the worn team never scrolls away.
function CritterShelf.view(config: any, items: any, opts: any, petOf: (any, string) -> any): { Row }
	local list = {}
	for _, row in rows(config, items, petOf) do
		if
			(not opts.rarity or row.rarity == opts.rarity)
			and (not opts.zone or row.zone == opts.zone)
		then
			table.insert(list, row)
		end
	end
	local zoneAt = {}
	for i, zone in config.zones do
		zoneAt[zone.id] = i
	end
	table.sort(list, function(a: Row, b: Row)
		if (a.item.equipped == true) ~= (b.item.equipped == true) then
			return a.item.equipped == true
		end
		if opts.sort == "rarity" and a.rank ~= b.rank then
			return a.rank > b.rank
		elseif opts.sort == "zone" and a.zone ~= b.zone then
			return (zoneAt[a.zone] or 0) > (zoneAt[b.zone] or 0)
		end
		return byPower(a, b)
	end)
	return list
end

-- The next value after `current` in `list`, wrapping; nil sits before the first (All).
function CritterShelf.cycle(list: { any }, current: any, allowNil: boolean?): any
	local i = (current ~= nil and table.find(list, current)) or 0
	if i >= #list then
		return if allowNil then nil else list[1]
	end
	return list[i + 1]
end

-- The capacity bar: its fill (0..1) and its Theme token.
function CritterShelf.capacity(count: number, cap: number): (number, string)
	local fill = if cap > 0 then math.clamp(count / cap, 0, 1) else 1
	local tone = CritterShelf.TONES[1].tone
	for _, step in CritterShelf.TONES do
		if fill >= step.at then
			tone = step.tone
		end
	end
	return fill, tone
end

return CritterShelf
