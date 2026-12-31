--!strict
-- Pure simulator rules shared by server and client (the client only uses them for display).

local CritterIndex = require("./CritterIndex")
local Enchant = require("./Enchant")
local EventEgg = require("./EventEgg")
local EventKites = require("./EventKites")
local Fuse = require("./Fuse")
local Workshop = require("./Workshop")
local PerkTree = require("./PerkTree")
local ZoneGen = require("./ZoneGen")

local Rules = {}

-- Breeze earned by one training click.
function Rules.trainGain(config: any, zoneId: string, multiplier: number): number
	local zone = Rules.zone(config, zoneId)
	return math.floor(config.train.base * (1 + (zone and zone.bonus or 0)) * multiplier)
end

-- A spec zone, or a generated one past the spec (shared/ZoneGen: id `z<n>`, up to its MAX).
-- ZoneGen.number memoizes the id->index map per zones table, so this is O(1), not a scan.
function Rules.zone(config: any, zoneId: string): any
	local n = ZoneGen.number(config, zoneId)
	if n ~= nil and n <= #config.zones then
		return config.zones[n]
	end
	return n and ZoneGen.zone(config, n)
end

-- Rebirth-gated zones (#793): a zone's optional `rebirths` must be reached before it can be
-- bought, so progression climbs on two axes (Breeze and rebirths).
Rules.ZONE_TEXT = { rebirths = "Needs %d rebirths", before = "Unlock the zone before" }

-- Free zones are always open; paid zones once bought (data.zones[id] = true); generated zones
-- up to data.reach, the farthest one bought (#1756).
function Rules.isUnlocked(config: any, data: any, zoneId: string): boolean
	local zone = Rules.zone(config, zoneId)
	if zone and zone.n then
		return (data.reach or 0) >= zone.n
	end
	return zone ~= nil and (zone.cost == 0 or (data.zones ~= nil and data.zones[zoneId] == true))
end

-- The farthest zone number `data` owns: its reach past the spec, else its last spec zone.
function Rules.farthest(config: any, data: any): number
	local top = 1
	for index, zone in config.zones do
		top = if Rules.isUnlocked(config, data, zone.id) then index else top
	end
	return math.max(top, data.reach or 0)
end

-- Buys a paid zone with the config's train currency through the economy ledger.
function Rules.unlockZone(
	config: any,
	economy: any,
	owner: any,
	data: any,
	zoneId: string
): (boolean, string?)
	local zone = Rules.zone(config, zoneId)
	if not zone or Rules.isUnlocked(config, data, zoneId) then
		return false, "nothing to unlock"
	elseif (data.rebirths or 0) < (zone.rebirths or 0) then
		return false, string.format(Rules.ZONE_TEXT.rebirths, zone.rebirths)
	elseif zone.n and Rules.farthest(config, data) ~= zone.n - 1 then
		return false, Rules.ZONE_TEXT.before -- generated zones open one by one, after the spec's
	end
	local delta = { currency = config.train.currency, amount = -zone.cost, reason = "Shop" }
	local ok, reason = economy:apply(owner, data, delta)
	if ok and zone.n then
		data.reach = zone.n
	elseif ok then
		data.zones = data.zones or {}
		data.zones[zoneId] = true
	end
	return ok, reason
end

-- First arrivals (#1756): marks `zoneId` visited and reports it the first time only, so the
-- client's big name card plays once per zone per save.
function Rules.visitZone(data: any, zoneId: string): boolean
	data.zoneVisits = data.zoneVisits or {}
	if data.zoneVisits[zoneId] then
		return false
	end
	data.zoneVisits[zoneId] = true
	return true
end

-- Price of the next training upgrade for a player at `level`.
function Rules.upgradeCost(config: any, level: number): number
	return math.floor(config.upgrade.cost * config.upgrade.growth ^ level)
end

-- Every 5th upgrade level is a milestone, another +100% training at the default bonus: the
-- client plays it as a wow rather than a plain reward.
Rules.UPGRADE_MILESTONE = 5

function Rules.isMilestone(level: number): boolean
	return level > 0 and level % Rules.UPGRADE_MILESTONE == 0
end

-- Buys the next training upgrade with the train currency; rebirth sets data.upgrade back to 0.
function Rules.buyUpgrade(config: any, economy: any, owner: any, data: any): (boolean, string?)
	local cost = Rules.upgradeCost(config, data.upgrade or 0)
	local delta = { currency = config.train.currency, amount = -cost, reason = "Shop" }
	local ok, reason = economy:apply(owner, data, delta)
	if ok then
		data.upgrade = (data.upgrade or 0) + 1
	end
	return ok, reason
end

-- The pet a full inventory lets go for a new hatch (#793): the least valuable unequipped one
-- the player holds another copy of, never one `held(uid)` says is busy (in an open trade), so
-- the index and its set bonuses never lose a pet. Nil when there is no such spare.
function Rules.spare(config: any, data: any, held: ((uid: string) -> boolean)?): string?
	local copies, best, bestValue = {}, nil, math.huge
	for uid, item in data.inventory or {} do
		-- A copy leaving in an open trade keeps nothing: only unheld copies count as kept.
		if not (held and held(uid)) then
			copies[item.id] = (copies[item.id] or 0) + 1
		end
	end
	for uid, item in data.inventory or {} do
		local pet = Rules.pet(config, item.id)
		local value = if pet then pet.value else 0
		-- A finished critter (a fused form, an enchant, its own power) is never the let-go.
		local upgraded = item.form ~= nil or item.enchant ~= nil or item.power ~= nil
		local free = not item.equipped
			and copies[item.id] > 1
			and not upgraded
			and not (held and held(uid))
		if free and (value < bestValue or (value == bestValue and uid < (best :: string))) then
			best, bestValue = uid, value
		end
	end
	return best
end

-- What `egg` costs `data` now: the spec's `egg.first` for a new save's first hatch of the
-- first zone's egg (no hatch counted and no pet held, so emptying the inventory never repeats
-- it), else its price (#888). egg.first is optional: read untyped.
function Rules.eggCost(config: any, egg: any, data: any): number
	local first = (config.egg :: any).first
	local fresh = (data.hatched or 0) == 0 and next(data.inventory or {}) == nil
	return if first and fresh and egg.id == config.zones[1].id then first else egg.cost
end
-- What a buy charges: a roll pays Rules.eggCost; a chosen pet bought outright (the paid
-- random item path) is priced from the egg's full cost, so it is never cheap.
function Rules.rollCost(config: any, egg: any, data: any, choice: string?): number
	return if choice then egg.cost else Rules.eggCost(config, egg, data)
end

-- Buys one egg: checks for inventory room (or a spare to let go, Rules.spare) first, then
-- spends the price (`cost`, the egg's by default, in `currency`, egg.currency by default), then
-- adds the pet picked by `roll` (server RNG). Returns the new item's uid.
function Rules.hatch(
	config: any,
	economy: any,
	inventory: any,
	owner: any,
	data: any,
	roll: () -> string,
	cost: number?,
	held: ((uid: string) -> boolean)?,
	currency: string?
): (string?, string?)
	if next(data.pendingTrades or {}) then
		return nil, "trade in progress" -- a hatch mid-trade could drop a copy the swap promised
	end
	local spare = nil
	if inventory:count(data) >= inventory.capacity then
		spare = Rules.spare(config, data, held)
		if not spare then
			return nil, "inventory full"
		end
	end
	local amount = -(cost or config.egg.cost)
	local price = { currency = currency or config.egg.currency, amount = amount, reason = "Shop" }
	local ok, reason = economy:apply(owner, data, price)
	if not ok then
		return nil, reason
	end
	if spare then
		inventory:remove(data, spare)
	end
	local uid, why = inventory:add(data, roll())
	if uid then
		data.hatched = (data.hatched or 0) + 1 -- ends the first-hatch price (Rules.eggCost)
	end
	return uid, why
end

-- Equipped critters' effective power for a Multipliers stack: the item's own or its
-- collectible's bonus, times a fused `form`'s power, plus an `enchant`'s bonus (#888).
function Rules.petBonuses(config: any, inventory: any, data: any): { number }
	local list = {}
	for _, item in data.inventory or {} do
		if item.equipped then
			local bonus = item.power or (inventory.collection.byId[item.id] or {}).bonus or 0
			if item.form and config.fuse then
				bonus = Fuse.power(config.fuse, item.form, bonus)
			end
			if item.enchant and config.enchant then
				bonus += Enchant.bonus(config.enchant, item.enchant)
			end
			table.insert(list, bonus)
		end
	end
	return list
end

-- Fuse machine (#888): `uids` must be `fuse.count` distinct uids the player owns, all one
-- critter id and none `held` (in an open trade — a consumed escrowed pet would void it);
-- the first keeps its slot with the rolled `form`, the rest are consumed and the fuse pays
-- `fuse.shards` Wind Shards. `random` is the server's die.
function Rules.fuseCritter(
	config: any,
	economy: any,
	inventory: any,
	owner: any,
	data: any,
	uids: { string },
	random: () -> number,
	held: ((uid: string) -> boolean)?
): (boolean, string?)
	if not config.fuse then
		return false, "no fuse machine"
	end
	if next(data.pendingTrades or {}) then
		return false, "trade in progress" -- a journaled swap may still be applying
	end
	if #uids ~= config.fuse.count then
		return false, `needs {config.fuse.count} of a kind`
	end
	local id, seen = nil, {}
	for _, uid in uids do
		local item = data.inventory and data.inventory[uid]
		if not item or seen[uid] then
			return false, "not owned"
		end
		if held and held(uid) then
			return false, "in a trade"
		end
		seen[uid] = true
		if id and item.id ~= id then
			return false, "not all one critter"
		end
		id = item.id
	end
	data.inventory[uids[1]].form = Fuse.form(config.fuse, random)
	for i = 2, #uids do
		inventory:remove(data, uids[i])
	end
	economy:apply(
		owner,
		data,
		{ currency = "Shards", amount = config.fuse.shards or 0, reason = "Gameplay" }
	)
	return true, data.inventory[uids[1]].form
end

-- Enchant altar (#888): charges the enchant's `cost` of `enchant.currency` and stamps
-- `enchant` on the item — one per critter, a second replaces the first.
function Rules.enchantCritter(
	config: any,
	economy: any,
	owner: any,
	data: any,
	uid: string,
	enchantId: string,
	held: ((uid: string) -> boolean)?
): (boolean, string?)
	local cost = config.enchant and Enchant.cost(config.enchant, enchantId)
	if not cost then
		return false, "unknown enchant"
	end
	if next(data.pendingTrades or {}) then
		return false, "trade in progress" -- a journaled swap may still be applying
	end
	local item = data.inventory and data.inventory[uid]
	if not item then
		return false, "not owned"
	end
	if held and held(uid) then
		return false, "in a trade"
	end
	local ok, reason = economy:apply(
		owner,
		data,
		{ currency = config.enchant.currency, amount = -cost, reason = "Shop" }
	)
	if not ok then
		return false, reason
	end
	item.enchant = enchantId
	return true, nil
end

-- One perk summed over the passes the player owns (`owns(passId)`): a number adds itself and
-- `true` counts 1; with `value`, a pass counts 1 when its perk equals it (a cosmetic's name).
-- A pass with `id = 0` is not on Roblox yet, so it is never owned and never looked up.
function Rules.passPerk(
	config: any,
	owns: (passId: number) -> boolean,
	key: string,
	value: any?
): number
	local total = 0
	for _, pass in config.monetization.passes do
		local perk = pass.perk[key]
		if perk ~= nil and pass.id ~= 0 and (value == nil or perk == value) and owns(pass.id) then
			total += if type(perk) == "number" and value == nil then perk else 1
		end
	end
	return total
end

-- Summed bonus of the passes the player owns, for the "pass" source.
function Rules.passBonus(config: any, owns: (passId: number) -> boolean): number
	return Rules.passPerk(config, owns, "bonus")
end

-- Egg luck (see framework Odds): 1 plus every owned pass's `luck` perk.
function Rules.luck(config: any, owns: (passId: number) -> boolean): number
	return 1 + Rules.passPerk(config, owns, "luck")
end

-- Equip slots: the spec's base, the rebirth critterSlot perks, the +3 Pet Slots pass and
-- any Index milestone slots (#888).
function Rules.equipSlots(
	config: any,
	rebirthSlots: number,
	passSlots: number,
	indexSlots: number?
): number
	return config.inventory.slots + rebirthSlots + passSlots + (indexSlots or 0)
end

-- MEGA HURRICANE (#888, spec `hurricane`, optional: read untyped): a storm starts `gap`
-- seconds (a server roll between gap[1] and gap[2]) after the last one ends, is announced
-- `warn` seconds ahead and lasts `lasts`. While on it adds `boost` to Breeze (the `event`
-- source), lifts everyone and rains storm eggs. The server publishes workspace attributes
-- HurricaneAt (the next or current storm's start, unix seconds) and HurricaneEnds; the HUD's
-- countdown reads them. "Skip the wait" (product action skipHurricane) moves HurricaneAt to now.
Rules.STORM_EGG_TRAINS = 40 -- a storm egg's Breeze (in trains) for a player who can't roll one
Rules.HURRICANE_TEXT = { warn = "%s in %ds!", on = "%s! x%s %s — %ds left" }
function Rules.hurricane(config: any): any?
	return (config :: any).hurricane
end
function Rules.hurricaneGap(config: any, roll: number): number
	local gap = (Rules.hurricane(config) :: any).gap
	return math.floor(gap[1] + roll * (gap[2] - gap[1]))
end
-- "calm", "warn" (inside the announcement), "on" or "over" for a storm starting at `at`.
function Rules.hurricanePhase(config: any, at: number, now: number): string
	local h: any = Rules.hurricane(config)
	if now >= at + h.lasts then
		return "over"
	end
	return if now >= at then "on" elseif now >= at - h.warn then "warn" else "calm"
end
-- The banner the HUD shows, nil while calm or over.
function Rules.hurricaneBanner(config: any, at: number, now: number): string?
	local h: any, phase = Rules.hurricane(config), Rules.hurricanePhase(config, at, now)
	if phase == "warn" then
		return string.format(Rules.HURRICANE_TEXT.warn, h.name, at - now)
	elseif phase == "on" then
		local left = at + h.lasts - now
		local mult = string.format("%.2f", h.boost + 1):gsub("%.?0+$", "") -- x5, x1.5: exact
		return string.format(Rules.HURRICANE_TEXT.on, h.name, mult, config.train.currency, left)
	end
	return nil
end

-- Rebirth Rocket (`rebirthGain`): a rebirth counts 1 + gain. The count stays whole (zone gates,
-- milestone perks and the OrderedDataStore board need it) and the fraction carries over in
-- data.rebirthCarry, so 0.5 adds 1 then 2. Returns the rebirths to add beyond the framework's 1.
function Rules.rebirthExtra(data: any, gain: number): number
	local total = gain + (data.rebirthCarry or 0)
	local extra = math.floor(total + 1e-9)
	local carry = total - extra
	data.rebirthCarry = if carry > 1e-9 then carry else nil
	return extra
end

-- Double Static (`eventCurrency`): every event-currency earn times 1 + the owned perk.
function Rules.eventEarn(amount: number, perk: number): number
	return math.floor(amount * (1 + perk))
end

-- Auto Hatch (`autoHatch`): what the server does for a player hatching `eggId` on their own:
-- "hatch" once a cooldown has passed, "wait" before, "stop" when they lost the pass, the egg's
-- zone is not theirs or they can't pay for one. It works anywhere, so no station check.
function Rules.autoHatch(
	config: any,
	data: any,
	eggId: string,
	owned: boolean,
	since: number,
	fast: boolean
): string
	local cost = math.huge
	for _, egg in Rules.eggs(config) do -- the price a tap would pay now, first hatch included
		cost = if egg.id == eggId then Rules.eggCost(config, egg, data) else cost
	end
	local currency = config.egg.currency
	if not owned or not Rules.isUnlocked(config, data, eggId) then
		return "stop"
	elseif (data.currencies[currency] or 0) < cost then
		return "stop"
	end
	return if since >= Rules.hatchCooldown(fast) then "hatch" else "wait"
end

-- Fast Hatch (`fastHatch`): half the hatch cooldown and reveal, and three eggs a tap.
Rules.HATCH = { cooldown = 1, fast = 0.5, triple = 3 }
function Rules.hatchCooldown(fast: boolean): number
	return Rules.HATCH.cooldown * (if fast then Rules.HATCH.fast else 1)
end
function Rules.hatchReveal(seconds: number, fast: boolean): number
	return seconds * (if fast then Rules.HATCH.fast else 1)
end
-- Fast Hatch owners may ask for three; a Triple Egg Open owner (#888, `trio`) gets three a tap.
function Rules.hatchCount(triple: boolean?, fast: boolean, trio: boolean?): number
	return if (triple and fast) or trio then Rules.HATCH.triple else 1
end

-- An egg is a paid random item when its currency can be bought with Robux (a product grants it).
function Rules.isPaid(config: any, currency: string): boolean
	for _, product in config.monetization.products do
		if product.id ~= 0 and product.grant.currency == currency then -- id 0: not sold yet
			return true
		end
	end
	return false
end

-- Whether the wheel sells extra spins for Robux (a live extraSpin product), which makes a
-- bought spin a paid random item: restricted players get DailySpin.fixed for it (#1566).
function Rules.spinIsPaid(config: any): boolean
	for _, product in config.monetization.products do
		if product.id ~= 0 and (product.grant or {}).action == "extraSpin" then
			return true
		end
	end
	return false
end

-- Per-zone eggs (#793): a zone's optional `egg` ({ name, cost }) is sold there; the top-level
-- `egg` is the first zone's unless that zone names its own. Every egg costs egg.currency. An
-- egg's id is its zone's id.
function Rules.eggs(config: any): { any }
	local eggs = {}
	for index, zone in config.zones do
		local egg = zone.egg or (if index == 1 then config.egg else nil)
		if egg then
			local currency = config.egg.currency
			table.insert(
				eggs,
				{ id = zone.id, name = egg.name, cost = egg.cost, currency = currency }
			)
		end
	end
	return eggs
end

-- The egg sold in `zoneId`, else the nearest one in a zone before it; with `open`, only in zones
-- it says are open (the first zone always is).
function Rules.eggFor(config: any, zoneId: string?, open: ((zoneId: string) -> boolean)?): any
	local gen = zoneId and Rules.zone(config, zoneId)
	zoneId = if gen and gen.n then gen.biome else zoneId -- a generated zone sells its biome's
	local eggs, found = Rules.eggs(config), nil
	for index, zone in config.zones do
		for _, egg in eggs do
			local sold = egg.id == zone.id and (index == 1 or not open or open(zone.id))
			found = if sold then egg else found
		end
		if zone.id == zoneId then
			break
		end
	end
	return found
end

-- What one egg hatches, in the shape Collectibles.new takes: the collectibles whose `zone` is
-- the egg's (the first zone's by default) and only the rarities they use, in the spec's order,
-- so a rarer tier (a Mythic) shows in the odds only of the eggs that hold one.
function Rules.eggPool(config: any, eggId: string): any
	local first, items, used, rarities = config.zones[1].id, {}, {}, {}
	for _, item in config.collection.collectibles do
		-- An `exclusive` critter only comes as a gift (playtime, streak: #888), never from an egg.
		-- A `global` critter (#888's one-in-a-million) hatches from every egg.
		if
			((item.zone or first) == eggId or (item :: any).global) and not (item :: any).exclusive
		then
			table.insert(items, item)
			used[item.rarity] = true
		end
	end
	for _, rarity in config.collection.rarities do
		if used[rarity.name] then
			table.insert(rarities, rarity)
		end
	end
	return { rarities = rarities, collectibles = items }
end

-- Roll sources and their odds tables, one per egg, for the paid-random-items gate
-- (tests/OddsGate.spec). Each event egg rolls on its own percentage table (`percent`);
-- the wheel's prizes are a source too once extra spins sell for Robux. `ui` names the
-- client surface that discloses the source's odds before the player pays.
function Rules.rollSources(config: any): { any }
	local paid, sources = Rules.isPaid(config, config.egg.currency), {}
	for _, egg in Rules.eggs(config) do
		local rarities = Rules.eggPool(config, egg.id).rarities
		table.insert(
			sources,
			{ name = egg.name, rarities = rarities, paid = paid, ui = "OddsShelf" }
		)
	end
	-- Event critter eggs (EventEgg): the hub event's odds are on the OddsShelf; a place
	-- event's are in that place's own shop (DuneStore).
	local eventEggs = {}
	if config.event and config.event.egg then
		table.insert(eventEggs, { event = config.event, ui = "OddsShelf" })
	end
	for _, event in config.events or {} do
		if event.egg then
			table.insert(eventEggs, { event = event, ui = "DuneStore" })
		end
	end
	for _, each in eventEggs do
		local rarities = {}
		for _, critter in each.event.egg.critters do
			table.insert(rarities, { name = critter.name, weight = critter.odds })
		end
		table.insert(sources, {
			name = each.event.egg.name,
			rarities = rarities,
			paid = Rules.isPaid(config, each.event.currency),
			percent = true,
			ui = each.ui,
		})
	end
	local prizes = {}
	for _, prize in Rules.SPIN.prizes do
		table.insert(prizes, { name = prize.name, weight = prize.weight })
	end
	table.insert(sources, {
		name = "Daily Spin",
		rarities = prizes,
		paid = Rules.spinIsPaid(config),
		ui = "DailySpin.rows",
	})
	return sources
end

-- Pet index sets: one per rarity, in the spec's order. Holding every pet of a set adds
-- SET_BONUS to the pet multiplier (the set-bonus preview reads SET_TEXT).
Rules.SET_BONUS = 0.25
Rules.SET_TEXT = "+%d%% %s"

-- The sets list is pure on the (immutable) spec, so it is built once per config: setBonus
-- rebuilt it on every stack read — every one of a sim run's ~27k income ticks (#1756).
-- Callers get the shared table back and must not mutate it.
local setsByConfig = setmetatable({}, { __mode = "k" })

function Rules.sets(config: any): { any }
	local sets = setsByConfig[config]
	if sets then
		return sets
	end
	sets = {}
	for _, rarity in config.collection.rarities do
		local items = {}
		for _, pet in config.collection.collectibles do
			if pet.rarity == rarity.name and not (pet :: any).exclusive then -- gifts stay extras
				table.insert(items, { id = pet.id, name = pet.name, rarity = pet.rarity })
			end
		end
		local bonus = string.format(Rules.SET_TEXT, Rules.SET_BONUS * 100, config.train.currency)
		table.insert(sets, { name = rarity.name, items = items, bonus = bonus })
	end
	setsByConfig[config] = sets
	return sets
end

-- Pet ids the player holds now ({ [id] = true }).
function Rules.owned(inventory: { [string]: any }?): { [string]: boolean }
	local owned, held: { [string]: any } = {}, inventory or {}
	for _, item in held do
		owned[item.id] = true
	end
	return owned
end

-- Index milestones (#888): the player's Index is the distinct collectibles they own; each
-- `collection.milestones` entry hit pays `breeze` to the stack and `slots` to equipSlots.
function Rules.indexCount(config: any, data: any): number
	local owned, count = Rules.owned(data.inventory), 0
	if next(owned) == nil then
		return 0 -- nothing held: no collectible can count
	end
	for _, pet in config.collection.collectibles do
		if owned[pet.id] then
			count += 1
		end
	end
	return count
end

-- The Index card's milestone rows (HardcodedUi wants player-facing strings in a table, #156).
Rules.INDEX_TEXT = {
	milestone = "Index %d/%d: %s",
	setLine = "%s set %s  ·  %s", -- a collection set's name, count and bonus on the board
	slot = "+%d critter slot",
	slots = "+%d critter slots",
}

-- A rung's trigger count: absolute `at`, or `pct` percent of the collectible total
-- (ceil, so endless content keeps every rung reachable, #888).
function Rules.milestoneAt(config: any, m: any): number
	if m.at then
		return m.at
	end
	return math.max(1, math.ceil(#config.collection.collectibles * (m.pct or 0) / 100))
end

-- One card line for a milestone: progress and what it pays.
function Rules.indexMilestoneLine(config: any, m: any, count: number): string
	local parts = {}
	if (m.breeze or 0) > 0 then
		table.insert(parts, string.format(Rules.SET_TEXT, m.breeze * 100, config.train.currency))
	end
	if (m.slots or 0) > 0 then
		table.insert(
			parts,
			string.format(m.slots == 1 and Rules.INDEX_TEXT.slot or Rules.INDEX_TEXT.slots, m.slots)
		)
	end
	local at = Rules.milestoneAt(config, m)
	return string.format(
		Rules.INDEX_TEXT.milestone,
		math.min(count, at),
		at,
		table.concat(parts, " · ")
	)
end

-- Every milestone with a `hit` flag, in spec order; the Index card shows them all.
function Rules.indexMilestones(config: any, data: any): { any }
	local count = data and Rules.indexCount(config, data) or 0
	local out = {}
	for _, m in config.collection.milestones or {} do
		local at = Rules.milestoneAt(config, m)
		table.insert(
			out,
			{ at = at, breeze = m.breeze or 0, slots = m.slots or 0, hit = count >= at }
		)
	end
	return out
end

function Rules.indexBreeze(config: any, data: any): number
	local count, total = (data and Rules.indexCount(config, data) or 0), 0
	-- Sum straight off the spec: indexMilestones' per-row tables are the Index card's job,
	-- and stack() reads this on every income tick (#1756). Same test as its `hit` flag.
	for _, m in config.collection.milestones or {} do
		total += if count >= Rules.milestoneAt(config, m) then m.breeze or 0 else 0
	end
	return total
end

function Rules.indexSlots(config: any, data: any): number
	local derived = 0
	for _, m in Rules.indexMilestones(config, data) do
		if m.hit then
			derived += m.slots
		end
	end
	-- Sticky peak (#888): a save that earned more slots under older rungs keeps them.
	local peak = math.max(derived, data and data.indexSlotsPeak or 0)
	if data then
		data.indexSlotsPeak = peak
	end
	return peak
end

-- Complete zone pages of the Critter Index (#1177): the server logs a hatch that completes one.
function Rules.indexZones(config: any, data: any): number
	return CritterIndex.complete(config, data.inventory)
end

-- The pet-source bonus from complete sets.
function Rules.setBonus(config: any, data: any): number
	local owned, bonus = Rules.owned(data.inventory), 0
	if next(owned) == nil then
		return 0 -- no set can be complete with nothing held
	end
	for _, set in Rules.sets(config) do
		local full = #set.items > 0
		for _, item in set.items do
			full = full and owned[item.id] == true
		end
		bonus += if full then Rules.SET_BONUS else 0
	end
	return bonus
end

-- The rebirth multiplier after `rebirths` (#975): each rebirth multiplies training by
-- 1 + bonusPerRebirth, so it compounds (x1.1^n at 0.1) and keeps pace with the rebirth cost's
-- growth instead of adding a flat step. A tampered save's count (1e30 rebirths, #2105) would
-- overflow the power to inf — crashing Multipliers.total's bonus assert or riding a grant
-- into a balance — so the exponent clamps at the last count whose result still fits a
-- double; past it the compounding has simply run out of numbers. Negative counts clamp to
-- x1, since the stack contract wants bonus >= 0.
function Rules.rebirthMultiplier(config: any, rebirths: number): number
	local growth = 1 + config.rebirth.bonusPerRebirth
	local log = math.log(growth)
	-- ln(1.7976931348623157e308), the largest double: the last `rebirths` whose power is finite.
	local last = if log > 0 then math.floor(709.782712893384 / log) else math.huge
	return growth ^ math.clamp(rebirths, 0, last)
end

-- Multipliers stack for this player: rebirths, equipped pets plus complete index sets,
-- upgrades, an optional pass bonus, the flown event kite and the perk tree (own groups, so each
-- multiplies everything, #981, #1179).
function Rules.stack(
	config: any,
	data: any,
	petBonuses: { number },
	passBonus: number
): { [string]: { number } }
	local pet = table.clone(petBonuses)
	table.insert(pet, Rules.setBonus(config, data))
	return {
		rebirth = { Rules.rebirthMultiplier(config, data.rebirths or 0) - 1 },
		pet = pet,
		pass = { passBonus },
		upgrade = { config.upgrade.bonus * (data.upgrade or 0) },
		kite = { Workshop.flown(data) }, -- the flown Kite Workshop kite (#852)
		eventKite = { EventKites.bonus(config, data) },
		-- Index milestone buffs (#888) and complete zone pages of the Critter Index (#1177)
		index = { Rules.indexBreeze(config, data), CritterIndex.bonus(config, data) },
		tree = { PerkTree.bonus(config, data, "train") }, -- perk tree levels, kept on rebirth (#1179)
	}
end

-- Free daily spins (#295 come-back hooks, framework DailySpin; #888's second at 15 minutes):
-- SPIN.needs[i] seconds of active play (a Train tap in the last SPIN.active seconds) earn the
-- i-th free spin a server day. A prize is a number
-- of Train taps at the player's current gain, so it stays worth having at every stage.
Rules.SPIN = {
	needs = { 300, 900 }, -- a free spin at 5 and 15 minutes of play (#888)
	active = 30,
	prizes = {
		{ name = "Nice", weight = 30, amount = 100 },
		{ name = "Great", weight = 20, amount = 200 },
		{ name = "Bigger", weight = 15, amount = 300 },
		{ name = "Huge", weight = 12, amount = 500 },
		{ name = "Lucky", weight = 10, amount = 800 },
		{ name = "Jackpot", weight = 8, amount = 1200 },
		{ name = "Mega", weight = 4, amount = 2500 },
		{ name = "Legendary", weight = 1, amount = 6000 },
	},
}
-- Gust Riding's Train button (#852): hold to pull, and the cue while a gust is in its window.
Rules.PULL_TEXT =
	{ hold = "Hold to train", release = "Release now!", perfect = "Perfect Pull x%d!" }
Rules.SPIN_TEXT = {
	button = "Spin (%d)",
	ready = "Free spin!",
	wait = "Spin in %s",
	won = "%s: +%s %s",
	extra = "%s R$%s",
	skip = "Skip %dm · %d %s",
	prize = "+%s %s", -- the reveal card's amount: +1.2K Breeze
	collect = "Collect",
	streak = "Daily streak", -- the spin stage's way to the streak calendar
}
function Rules.spinActive(lastTrain: number?, now: number): boolean
	return lastTrain ~= nil and now - lastTrain <= Rules.SPIN.active
end

-- Session summary (#295 part 20): what this session earned, then how close the next zone (or,
-- with every zone open, the next rebirth) is; one tap away whenever the player pauses.
Rules.SESSION =
	{ button = "Goals", hatched = "pets hatched", rebirths = "rebirths", rebirth = "Rebirth" }
function Rules.session(): { earned: number, hatched: number, rebirths: number }
	return { earned = 0, hatched = 0, rebirths = 0 }
end

function Rules.sessionGains(config: any, session: any): { [string]: number }
	return {
		[config.train.currency] = session.earned,
		[Rules.SESSION.hatched] = session.hatched,
		[Rules.SESSION.rebirths] = session.rebirths,
	}
end

-- `seen`: the goal rail's view (balance, unlocked zones, rebirths).
function Rules.sessionMilestone(config: any, seen: any): any
	local balance = math.floor(seen.balance)
	for _, zone in config.zones do
		if zone.cost > 0 and not seen.unlocked[zone.id] then
			return { name = zone.name, progress = balance, needed = zone.cost }
		end
	end
	local rebirth = config.rebirth
	local cost = math.floor(rebirth.baseCost * rebirth.growth ^ seen.rebirths)
	return { name = Rules.SESSION.rebirth, progress = balance, needed = cost }
end

-- Momentum (#295 compulsion loop): Train taps in a row build a combo, +COMBO.step a level up to
-- COMBO.max (+50%); a gap longer than COMBO.window seconds drops it back to 1. Auto Train never
-- builds it: the combo rewards hands-on play. Server-side only; the client just shows it.
-- `hud` shows the ComboMeter chip beside Train; Kite Rush hides it (12-27), the bonus stays.
Rules.COMBO = { window = 1.5, step = 0.025, max = 21, hud = false }
Rules.COMBO_TEXT = "Combo x%d"
function Rules.combo(level: number?, last: number?, now: number): number
	if level and last and now - last <= Rules.COMBO.window then
		return math.min(level + 1, Rules.COMBO.max)
	end
	return 1
end

function Rules.comboBonus(level: number?): number
	return ((level or 1) - 1) * Rules.COMBO.step
end

-- Egg pity (#295 compulsion loop): bad luck still counts. Each egg keeps its own run of rolled
-- hatches of its commonest rarity: data.eggDry for the first zone's egg (nil on older saves),
-- data.eggsDry[eggId] for the others (#793). The PITY_AFTER-th is rarer for sure, from the pool
-- of the egg's rarer pets. The odds list shows the meter, so the odds stay disclosed.
Rules.PITY_AFTER = 10
Rules.PITY_TEXT = "%s or rarer for sure in %d"
local function dry(config: any?, data: any, eggId: string?): number
	if not config or not eggId or eggId == config.zones[1].id then
		return data.eggDry or 0
	end
	return (data.eggsDry or {})[eggId] or 0
end

function Rules.pityLeft(data: any, config: any?, eggId: string?): number
	return math.max(1, Rules.PITY_AFTER - dry(config, data, eggId))
end

-- The pity pool of one egg (the first zone's by default): its pool without its own commonest
-- rarity (the first one it holds), so a single-rarity egg promises nothing.
function Rules.pityPool(config: any, eggId: string?): any
	local pool = Rules.eggPool(config, eggId or config.zones[1].id)
	local commonest = pool.rarities[1] and pool.rarities[1].name
	-- A global (one-in-a-million) critter keeps its true odds: pity never lifts it, and a
	-- rarity left with no items drops out (Collectibles.new wants a nonempty bucket each).
	local items, used = {}, {}
	for _, item in pool.collectibles do
		if item.rarity ~= commonest and not (item :: any).global then
			table.insert(items, item)
			used[item.rarity] = true
		end
	end
	local rarities = {}
	for _, rarity in pool.rarities do
		if used[rarity.name] then
			table.insert(rarities, rarity)
		end
	end
	return { rarities = rarities, collectibles = items }
end

function Rules.afterRoll(config: any, data: any, rarity: string, eggId: string?)
	local egg = eggId or config.zones[1].id
	local rarities = Rules.eggPool(config, egg).rarities
	local run = if rarities[1] and rarity == rarities[1].name then dry(config, data, egg) + 1 else 0
	if egg == config.zones[1].id then
		data.eggDry = run
	else
		data.eggsDry = data.eggsDry or {}
		data.eggsDry[egg] = run
	end
end

-- Game feel: tapping an egg you can't afford yet makes it wobble and bonk you (the comedy
-- block's funny fail). It costs nothing and plays at most once every FUMBLE_SECONDS per player,
-- so mashing the egg doesn't spam. A full inventory is not funny: it is a goal (sell or rebirth).
Rules.FUMBLE_SECONDS = 3
function Rules.fumbles(reason: string?, last: number?, now: number): boolean
	local broke = reason ~= nil and string.find(reason, "^not enough") ~= nil
	return broke and (last == nil or now - last >= Rules.FUMBLE_SECONDS)
end

-- Short number for small screens: 999, 1.2K, 3.4M, 5.6B, 7.8T.
function Rules.abbreviate(n: number): string
	-- Up to decillions (1e33): simulator numbers climb far past trillions.
	local units = {
		{ size = 1e33, suffix = "Dc" },
		{ size = 1e30, suffix = "No" },
		{ size = 1e27, suffix = "Oc" },
		{ size = 1e24, suffix = "Sp" },
		{ size = 1e21, suffix = "Sx" },
		{ size = 1e18, suffix = "Qi" },
		{ size = 1e15, suffix = "Qa" },
		{ size = 1e12, suffix = "T" },
		{ size = 1e9, suffix = "B" },
		{ size = 1e6, suffix = "M" },
		{ size = 1e3, suffix = "K" },
	}
	if math.abs(n) >= 1e36 then -- past the suffixes (generated zones, #1756): 1.2e45
		local e = math.floor(math.log10(math.abs(n)))
		e += if math.abs(n) / 10 ^ e >= 10 then 1 else 0 -- log10's rounding at exact powers
		return string.format("%.1fe%d", math.floor(n / 10 ^ e * 10) / 10, e)
	end
	for _, unit in units do
		if math.abs(n) >= unit.size then
			return string.format("%.1f%s", math.floor(n / unit.size * 10) / 10, unit.suffix)
		end
	end
	return tostring(math.floor(n))
end

-- A multiplier for display (#975), rounded down: x1.04 and x2.5 under 10, x15.5 under 1000,
-- then the abbreviate suffixes (x1.2K, x3.4M), so a deep zone's x1.2Dc still fits a phone row.
function Rules.times(n: number): string
	if n >= 1e3 then
		return Rules.abbreviate(n)
	end
	local places = if n < 10 then 2 else 1
	local text = string.format(`%.{places}f`, math.floor(n * 10 ^ places + 1e-6) / 10 ^ places)
	return (string.gsub(string.gsub(text, "0+$", ""), "%.$", ""))
end

-- Leaderboard rows for the HUD: the top `entries` ({ rank, name, score }), then the viewer's
-- own row with how many more rebirths pass the next rank above them, a "just one more" goal.
function Rules.boardRows(entries: { any }, userId: number, score: number): { string }
	local rows, listed, above = {}, false, nil
	for _, entry in entries do
		listed = listed or entry.userId == userId
		above = if entry.score > score then entry else above
		table.insert(rows, `#{entry.rank} {entry.name} {Rules.abbreviate(entry.score)}`)
	end
	local you = `You {Rules.abbreviate(score)}`
	if listed then
		return rows
	elseif above then
		table.insert(rows, `{you}  +{above.score - score + 1} to #{above.rank}`)
	else
		table.insert(rows, `{you}  #1`)
	end
	return rows
end

-- Pet trades: at most `size` pets a side; the richer side is worth at most maxValueRatio x.
Rules.TRADE = { size = 3, maxValueRatio = 4 }

-- Pets from a paid egg trade only when both players may trade paid items (#93).
function Rules.canTrade(
	eggIsPaid: boolean,
	allowed: (player: any) -> boolean,
	a: any,
	b: any
): boolean
	return not eggIsPaid or (allowed(a) and allowed(b))
end

-- The offer after tapping `uid`: toggles it in or out of `current`.
function Rules.toggleOffer(current: { string }, uid: string): { string }
	local offer = table.clone(current)
	local index = table.find(offer, uid)
	if index then
		table.remove(offer, index)
	else
		table.insert(offer, uid)
	end
	return offer
end

-- Who Trade asks: the closest of `others` ({ player, position }) within `range` studs.
function Rules.nearest(origin: Vector3, others: { any }, range: number): any
	local best, bestDistance = nil, range
	for _, other in others do
		local distance = (other.position - origin).Magnitude
		if distance <= bestDistance then
			best, bestDistance = other.player, distance
		end
	end
	return best
end

function Rules.pet(config: any, id: string): any
	for _, pet in config.collection.collectibles do
		if pet.id == id then
			return pet
		end
	end
	for _, critter in EventEgg.collectibles(config) do -- the event egg's critters (#981)
		if critter.id == id then
			return critter
		end
	end
	return nil
end

function Rules.petName(config: any, id: string): string
	local pet = Rules.pet(config, id)
	return if pet then pet.name else id
end

-- One side's view of an open trade: its own offered uids, the other side's pet names, and
-- the confirmations as { mine, theirs }. Built on the server; the client only shows it.
function Rules.tradeView(config: any, trade: any, player: any, other: any, otherData: any): any
	local theirs = {}
	for _, uid in trade.offers[other] do
		local item = otherData and otherData.inventory[uid]
		table.insert(theirs, if item then Rules.petName(config, item.id) else "?")
	end
	local confirmed = { trade.confirmed[player] == true, trade.confirmed[other] == true }
	return { mine = trade.offers[player], theirs = theirs, confirmed = confirmed }
end

-- HUD goal strings (translated through the string table, never literals in the client).
Rules.GOAL_TEXT = {
	upgrade = "Buy %s Lv %d",
	egg = "Hatch a %s",
	zone = "Unlock %s",
	zoneGate = "%s: %d rebirths",
	rebirth = "Rebirth: x%s at %s", -- one line in the phone goal bar (#722)
	index = "Find every pet: %d/%d",
	-- The Goals board (#1178): its two headings, a ready card's chip and button, and the stamp.
	next = "Next up",
	session = "This session",
	ready = "Ready!",
	go = "Go",
	done = "Done!",
	percent = "%d%%",
	count = "%s/%s", -- the quest line's progress beside its goal, "3.2K/5K" (#1144)
	short = "%s to go", -- a near-miss whose amounts abbreviate alike: what is left (#1144)
}

-- Collectible ids, built once per (immutable) spec like setsByConfig above: the index goal
-- counts the held set `seen.pets` against it, so the rail's 10 Hz tick walks the handful of
-- ids held instead of every spec row, and an empty inventory never walks at all (#1756).
-- A held-count or table-identity cache would go stale (trades swap pets at a constant
-- count; callers rebuild `seen` each tick); counting the held side is identical because
-- spec ids are unique (Collectibles.new asserts it) and non-collectible ids never match.
local indexIdsByConfig = setmetatable({}, { __mode = "k" })

local function indexIds(config: any): { [any]: boolean }
	local ids = indexIdsByConfig[config]
	if not ids then
		ids = {}
		for _, pet in config.collection.collectibles do
			ids[pet.id] = true
		end
		indexIdsByConfig[config] = ids
	end
	return ids
end

-- The goal queue for the goal rail (soonest first, progress 0..1), from what the client sees.
-- `have`/`need` are the amounts behind the progress, for the quest line's count (#1144):
-- `seen` = { balance, rebirths, unlocked = { [zoneId] = true }, pets = { [petId] = true },
-- hatched (pets held), full, upgrade (level), egg (the egg in reach, Config.egg by default),
-- eggCost (what a roll of it costs now, the first-hatch price included; egg.cost by default) }. Next egg (30 s), next zone (5 min), next rebirth (session), then the full index.
function Rules.goals(config: any, seen: any): { any }
	local text, balance = Rules.GOAL_TEXT, seen.balance
	local function toward(cost: number): number
		return if cost <= 0 then 1 else math.min(1, balance / cost)
	end
	local level = seen.upgrade or 0
	local upgradeCost = Rules.upgradeCost(config, level)
	local queue: { any } = { -- the next upgrade: the fastest goal, and every one speeds up the rest
		{
			id = `upgrade:{level}`,
			text = string.format(text.upgrade, config.upgrade.name, level + 1),
			progress = toward(upgradeCost),
			have = balance,
			need = upgradeCost,
		},
	}
	if not seen.full then
		local egg = seen.egg or config.egg
		table.insert(queue, {
			id = `egg:{seen.hatched}`,
			text = string.format(text.egg, egg.name),
			progress = toward(seen.eggCost or egg.cost),
			have = balance,
			need = seen.eggCost or egg.cost,
		})
	end
	for _, zone in config.zones do
		if zone.cost > 0 and not seen.unlocked[zone.id] then
			local need = zone.rebirths or 0 -- a rebirth gate shows in the goal, not as a silent no
			local gated = seen.rebirths < need
			local goal = {
				id = `zone:{zone.id}`,
				text = if gated
					then string.format(text.zoneGate, zone.name, need)
					else string.format(text.zone, zone.name),
				progress = if gated
					then math.min(toward(zone.cost), seen.rebirths / need)
					else toward(zone.cost),
				have = if gated then seen.rebirths else balance, -- a gate counts its rebirths
				need = if gated then need else zone.cost,
			}
			table.insert(queue, goal)
			break
		end
	end
	local rebirth = config.rebirth
	local cost = math.floor(rebirth.baseCost * rebirth.growth ^ seen.rebirths)
	local multiplier = Rules.times(Rules.rebirthMultiplier(config, seen.rebirths + 1))
	local label = string.format(text.rebirth, multiplier, Rules.abbreviate(cost))
	table.insert(queue, {
		id = `rebirth:{seen.rebirths}`,
		text = label,
		progress = toward(cost),
		have = balance,
		need = cost,
	})
	local found, total = 0, #config.collection.collectibles
	if next(seen.pets) ~= nil then
		local ids = indexIds(config)
		for id, held in seen.pets do
			found += if held and ids[id] then 1 else 0
		end
	end
	if found < total then
		table.insert(queue, {
			id = "index",
			text = string.format(text.index, found, total),
			progress = found / total,
		})
	end
	return queue
end

-- Return hooks, on the server's clock (unix seconds, UTC). The daily streak (Config.liveops)
-- pays the egg's currency in egg-sized steps; offline earnings pay a fifth of a train a
-- second at the player's best zone and multiplier, for at most 8 hours away.
Rules.OFFLINE = { cap = 8 * 3600, trainsPerSecond = 0.2, min = 60 }
-- Top-bar menu labels (#585). The daily card leads with its prize wheel, so it reads "Spin".
Rules.MENU_TEXT = {
	shop = "Shop",
	index = "Index",
	daily = "Spin",
	play = "Play",
	atlas = "Sky Atlas", -- the endless level map's card, opened from the top of Play (#1756)
	codes = "Codes",
	settings = "Settings",
}

-- Quest card text (#849), one table so it can be translated (#156).
Rules.QUEST_TEXT = {
	title = "Quests",
	challenges = "Challenges",
	weekly = "Weekly",
	claim = "Claim",
	claimAll = "Claim all", -- the ready header's button: one claim call per ready pick
	claimed = "Done",
	secReady = "Ready to claim", -- the board's phone-first sections (#1756)
	secActive = "In progress",
	stamp = "Claimed!", -- the red ink stamp on a claimed note (#1180)
	wait = "...", -- a tapped Claim while the server confirms
	event = "Tempest", -- the event questline's tab on the board
	minutes = "%dm", -- a boost reward's badge on its note
	times = "x%d", -- a banked-hatch reward's badge
	resets = "Resets in %s",
	boost = "%s min %s boost",
	kind = {
		train = "Train %s taps",
		earn = "Earn %s %s",
		hatch = "Hatch %s critters",
		unlockZone = "Unlock %s zones",
		rebirth = "Rebirth %s times",
		playMinutes = "Play %s minutes",
	},
	icons = {
		train = "⚡",
		earn = "💨",
		hatch = "🥚",
		unlockZone = "🗺️",
		rebirth = "⭐",
		playMinutes = "⏱️",
		done = "✓",
	},
}

-- A pick's goal line for the card ("Earn 2K Breeze"); extra format args are ignored.
function Rules.questText(pick: any, currency: string): string
	return string.format(
		Rules.QUEST_TEXT.kind[pick.kind] or "%s",
		Rules.abbreviate(pick.goal),
		currency
	)
end

-- The short amount on a note's reward glyph: "5", "10m" or "x1" (a title or hat shows none).
function Rules.questBadge(reward: any): string
	local text, boost = Rules.QUEST_TEXT, type(reward) == "table" and reward.boost
	if type(reward) ~= "table" then
		return ""
	elseif reward.amount then
		return Rules.abbreviate(reward.amount)
	elseif reward.minutes or type(boost) == "table" then
		return string.format(text.minutes, reward.minutes or boost.minutes or 0)
	end
	return if reward.hatch then string.format(text.times, reward.hatch) else ""
end
-- What a finished pick pays, for its Claim button.
function Rules.questReward(reward: any): string
	if reward.currency then
		return `{Rules.abbreviate(reward.amount or 0)} {reward.currency}`
	end
	return string.format(Rules.QUEST_TEXT.boost, reward.minutes or 0, reward.boost or "?")
end
-- Sky Journey card text (#852 lane E), one table so it can be translated (#156).
Rules.JOURNEY_TEXT = {
	title = "Sky Journey",
	how = "Train, hatch and unlock zones to earn points",
	step = "Step %d of %d: %s",
	points = "%s / %s pts",
	claim = "Claim prize",
	locked = "Keep playing to claim",
	upcoming = "Coming up",
	later = "Step %d: %s",
	done = "Journey complete!",
}
-- HUD card text (#839), one table so it can be translated (#156).
Rules.HUD_TEXT = {
	quests = "Quests", -- the present button (its gift icon is #1194 art): weeklies and challenges
	journey = "Journey", -- the right-column opener for the Sky Journey card
	need = "Need %s",
	owned = "Owned",
	equipped = "Your critters - %d/%d equipped, tap to equip",
	close = "×", -- panel close glyph
	copies = "x%d", -- dupes badge on an inventory cell
	go = "Go",
	allZones = "All zones open",
	hatch = "Hatch a random critter",
	hatchSkip = "Skip", -- the hatch reveal's skip button (#1140)
	hatchOk = "Nice!", -- and the same button once the critter shows
	perTap = "x%s %s per tap",
	upgradeLevel = "%s Lv %d",
	upgradeWhat = "+%d%% %s per tap",
	rebirth = "Rebirth",
	zoneUnlocked = "Zone unlocked!",
	zoneArrival = "New sky discovered",
	zoneName = "%s  x%s",
	redeem = "Redeem",
	codeBox = "Enter a code",
	codeHint = "Type a code, then Redeem",
	codeWait = "Checking...",
	codeOops = "Try again in a moment",
	levelUp = "Level up!", -- the level disc while the next upgrade is affordable
	levelPct = "Lv %d%s %d%%", -- level, star tag and progress percent (levelLine fills it)
	equipHint = "Your critters - tap to equip", -- index heading until the first count refresh
	buyPet = "Buy %s %s", -- the egg card's direct pet purchase
	fuseReady = "x%d ready", -- a fuse tile's collected sets count
	devOverlay = "Dev overlay", -- Studio-only tuning panel's title
}
-- The price button reads HUD_TEXT.need ("Need <n>") when the balance is short; its tap
-- tells that from an affordable buy by matching the format's fixed prefix.
function Rules.needsMore(text: string): boolean
	local prefix = (string.gsub(Rules.HUD_TEXT.need, "%%s", ""))
	return text:sub(1, #prefix) == prefix
end

-- The level disc's "Lv 12 ★3 84%" readout: level, star tag (when rebirthed) and progress.
function Rules.levelLine(level: number, stars: number, percent: number): string
	return string.format(
		Rules.HUD_TEXT.levelPct,
		level,
		if stars > 0 then ` ★{stars}` else "",
		percent
	)
end

-- The rebirth card's info rows and footer (shown by refreshRebirth).
Rules.REBIRTH_TEXT = {
	now = "%d rebirths: x%s %s",
	next = "Next: x%s %s",
	reset = "Resets %s. Keeps critters and zones.",
	what = "Start over: x%s %s, again each rebirth",
}
-- Perks card lines, one per pass perk or product grant (2026-12-26 passes and products).
Rules.PERK_TEXT = {
	bonus = "x%s %s forever",
	autoTrain = "Trains for you, forever",
	luck = "Luckier hatches, forever",
	slots = "+%d critter slots, forever",
	fastHatch = "2x faster hatches, hatch 3",
	autoHatch = "Hatches for you, anywhere",
	rebirthGain = "Each rebirth counts x%s",
	warp = "Warp to any zone you own",
	eventCurrency = "x%d event currency",
	cosmetic = "Rainbow kite trail + tag",
	forever = "Yours forever",
	currency = "+%s %s",
	boost = "x2 %s for %d min",
	crate = "%d min of your income",
	raidRevive = "Back on the deck mid-raid",
	soon = "Soon",
	timer = "%s %d:%02d",
	timers = "x2 %s",
	hatch3 = "Hatch 3 random critters",
	warpGo = "Warp",
	on = "On",
	off = "Off",
	names = { breeze = "Breeze", luck = "Luck" },
}

-- A Perks row's line for a pass or product, from Rules.PERK_TEXT.
function Rules.shopLine(config: any, item: any): string
	local text, perk, grant = Rules.PERK_TEXT, item.perk or {}, item.grant
	if grant and grant.currency then
		return string.format(text.currency, Rules.abbreviate(grant.amount), grant.currency)
	elseif grant and grant.action == "boost" then
		return string.format(
			text.boost,
			text.names[grant.boost] or grant.boost,
			grant.seconds // 60
		)
	elseif grant and grant.action == "crate" then
		return string.format(text.crate, grant.seconds // 60)
	elseif grant and text[grant.action] then
		return text[grant.action]
	elseif perk.bonus then
		return string.format(text.bonus, tostring(1 + perk.bonus), config.train.currency)
	elseif perk.slots then
		return string.format(text.slots, perk.slots)
	elseif perk.eventCurrency then
		return string.format(text.eventCurrency, 1 + perk.eventCurrency)
	elseif perk.rebirthGain then
		return string.format(text.rebirthGain, tostring(1 + perk.rebirthGain))
	end
	for _, key in { "autoTrain", "luck", "fastHatch", "autoHatch", "warp", "cosmetic" } do
		if perk[key] then
			return text[key]
		end
	end
	return text.forever
end

-- Whether the Perks card shows an item now: Static Pack (the event currency) only while the
-- event runs, Raid Revive only during a raid, Extra Spin never (it sells on the wheel card).
function Rules.shopShows(config: any, item: any, eventOn: boolean, raidOn: boolean): boolean
	local grant, event = item.grant or {}, config.event or {}
	if grant.action == "raidRevive" then
		return raidOn
	elseif grant.currency ~= nil and grant.currency == event.currency then
		return eventOn
	end
	return grant.action ~= "extraSpin"
end

-- The HUD notice for running paid boosts (2x Breeze / 2x Luck), nil when none runs.
function Rules.boostBanner(left: { [string]: number }): string?
	local parts = {}
	for _, name in { "breeze", "luck" } do
		local s = left[name] or 0
		if s > 0 then
			local shown = Rules.PERK_TEXT.names[name]
			table.insert(parts, string.format(Rules.PERK_TEXT.timer, shown, s // 60, s % 60))
		end
	end
	return if #parts > 0
		then string.format(Rules.PERK_TEXT.timers, table.concat(parts, " "))
		else nil
end

-- Kite Workshop card text (#852 lane F), one table so it can be translated (#156).
Rules.WORKSHOP_TEXT = {
	title = "Workshop",
	craft = "Craft best kite +%d%%",
	need = "Find a %s part to craft",
	kites = "Your kites",
	kite = "Kite %d: +%d%% training",
	fly = "Fly kite %d",
	flying = "Flying kite %d",
	parts = "Your parts",
	part = "%s (%s) x%d",
	shiny = "Shiny %s (%s) x%d",
	empty = "Perfect Pulls and Sky Rings drop kite parts",
	icons = { kite = "🪁", part = "🧩", shiny = "✨" },
}
-- Keyboard and gamepad shortcuts for the menus (device/Actions; KeyCode names). Daily (F3,
-- ButtonL1), Settings (F4, ButtonY) and Leaderboards (L, ButtonX) bind in their panels.
Rules.MENU_KEYS = { shop = { "F1", "ButtonR1" }, index = { "F2", "ButtonR2" } }
Rules.HOOK_TEXT = { away = "While you were away: +%s %s" }

-- The highest-bonus zone the player owns (where offline training happens).
function Rules.bestZone(config: any, data: any): string
	if (data.reach or 0) > #config.zones then
		return ZoneGen.id(data.reach) -- generated zones only climb
	end
	local best = config.zones[1]
	for _, zone in config.zones do
		if zone.bonus > best.bonus and Rules.isUnlocked(config, data, zone.id) then
			best = zone
		end
	end
	return best.id
end

-- Offline earnings for the time since data.lastSeen, at `rate` per train; 0 for a new save
-- or a short gap.
function Rules.offline(data: any, rate: number, now: number): number
	local away = math.min(now - data.lastSeen, Rules.OFFLINE.cap)
	if data.lastSeen <= 0 or away < Rules.OFFLINE.min then
		return 0
	end
	return math.floor(away * Rules.OFFLINE.trainsPerSecond * rate)
end

-- The AFK Cloud (#888): a floating island off the plaza where standing still banks trains
-- of the train currency at a tenth of a tap a second — a real pause, not a fake input, so
-- the idle kick stays fair — plus an `AFK Gift` every `giftEvery` seconds. `data.afk` is
-- { pot (unclaimed trains), giftIn (seconds to the next gift) } and lazy-inits, so old
-- saves need no migration. Paying a fraction of a tap keeps it below active play.
Rules.AFK = {
	name = "AFK Cloud",
	rate = 0.1,
	giftEvery = 900,
	gift = 120, -- trains a gift drops into the pot
	x = 0,
	y = 8, -- the pad's top surface; a ramp from the plaza climbs to it
	z = -86, -- (#1756) off the 108-stud plaza's back edge, a 12-stud ramp run out
	size = 40, -- 24 -> 40: 2.8x the pad to rest on, sized to the bigger plaza
}
Rules.AFK_TEXT = {
	banner = "AFK +%s · gift %d:%02d", -- terse: the slot fits 22 characters on a phone
	paid = "AFK Cloud paid +%s %s",
	gift = "AFK Gift: +%s %s banked",
	go = "Go AFK", -- the cloud pad's hop to the AFK island place (#972)
}

-- The plaza machine prompts (#888): the panels open off the prompt's Name, this is the
-- player's text on it.
Rules.MACHINE_TEXT = {
	fuse = "Fuse Machine",
	fuseGo = "Fuse",
	enchant = "Enchant Altar",
	enchantGo = "Enchant",
}

-- Whether `pos` (a HumanoidRootPart.Position) is on the pad: its footprint plus a small
-- ledge, and a y band that forgives the root's offset and a hop.
function Rules.onAfk(pos: any, pad: any): boolean
	local centre, top = pad.Position, pad.Position.Y + pad.Size.Y / 2
	return math.abs(pos.X - centre.X) <= pad.Size.X / 2 + 2
		and math.abs(pos.Z - centre.Z) <= pad.Size.Z / 2 + 2
		and pos.Y > top - 6
		and pos.Y < top + 16
end

-- One second stood on the cloud: trickle a tenth of a train into the pot, tick the gift
-- clock and report whether a gift just landed.
function Rules.afkSecond(data: any): boolean
	local afk = data.afk or { pot = 0, giftIn = Rules.AFK.giftEvery }
	data.afk = afk
	afk.pot += Rules.AFK.rate
	afk.giftIn -= 1
	local gift = afk.giftIn <= 0
	if gift then
		afk.giftIn = Rules.AFK.giftEvery
		afk.pot += Rules.AFK.gift
	end
	return gift
end

-- The trains banked in the pot, draining it (on leaving the cloud or on join).
function Rules.afkClaim(data: any): number
	local pot = if data.afk then data.afk.pot else 0
	if data.afk then
		data.afk.pot = 0
	end
	return pot
end

-- The AFK place (#972): a third place in the experience running a calm cloud island. A
-- `session` is the server's per-visit table — never the save — so the chest ladder and
-- the trickle cap reset each visit; that is what caps AFK pay per session like offline
-- earnings cap the away time. The ~20-minute idle kick stands (no workaround): `stay`
-- flags when the "tap to stay" nudge shows, and the chests pay out around it.
Rules.AFK_ISLAND = {
	spinEvery = 600, -- a free wheel spin every 10 minutes on the island
	cap = 3600, -- trickle seconds paid per session, through the last chest's minute
	stay = 1080, -- the nudge shows this far into a visit, ahead of the kick
	popEvery = 60, -- a breeze orb pops up each minute of a visit
	popFor = 10, -- ...and drifts off after this many seconds untapped
	popTrains = 6, -- its pocketful of trains, scaled by the player's gain
	chests = {
		{ at = 300, trains = 30 },
		{ at = 900, trains = 120 },
		{ at = 1800, trains = 360 },
		{ at = 3600, trains = 1200 },
	},
}
Rules.AFK_ISLAND_TEXT = {
	rate = "+%s/min", -- the paper rate chip (#1190): whole trains a minute
	chest = "Chest %d",
	paid = "+%s %s",
	pop = "Pop!",
	prize = "%s +%s %s",
	spin = "Spin in %d:%02d",
	spinReady = "Free spin!",
	stay = "Tap to stay!",
	back = "Back", -- the small corner chip; its arrow medallion says where (#1190)
}

-- A fresh AFK-island session: whole-train carry, paid trickle seconds, elapsed seconds,
-- claimed chest indices, and the free-spin clock.
function Rules.afkIsland(): any
	return {
		elapsed = 0,
		carry = 0,
		paid = 0,
		chests = {},
		spinIn = Rules.AFK_ISLAND.spinEvery,
		popIn = Rules.AFK_ISLAND.popEvery,
	}
end

-- One second on the island: banks the cloud's trickle (scaled by `gain`, the player's
-- multiplier at their best zone) until `cap` paid seconds, and ticks the spin clock.
-- Returns the whole trains payable this second.
function Rules.afkIslandSecond(session: any, gain: number): number
	session.elapsed += 1
	local pay = 0
	if session.paid < Rules.AFK_ISLAND.cap then
		session.paid += 1
		session.carry += Rules.AFK.rate * gain
		pay = math.floor(session.carry + 1e-9) -- the epsilon forgives 0.1's float drift
		session.carry -= pay
	end
	if session.spinIn > 0 then
		session.spinIn -= 1
	end
	if session.popIn > 0 then
		session.popIn -= 1
	end
	return pay
end

-- The index of the first unclaimed chest whose minute came, else nil.
function Rules.afkIslandChest(session: any): number?
	for i, chest in Rules.AFK_ISLAND.chests do
		if not session.chests[i] and session.elapsed >= chest.at then
			return i
		end
	end
	return nil
end

-- Claim chest `i`: the trains it pays, or nil when it isn't claimable yet (or again).
function Rules.afkIslandChestTake(session: any, i: number): number?
	local chest = Rules.AFK_ISLAND.chests[i]
	if not chest or session.chests[i] or session.elapsed < chest.at then
		return nil
	end
	session.chests[i] = true
	return chest.trains
end

-- Spend the ready free spin: true and the clock resets, false while it still runs.
function Rules.afkIslandSpinTake(session: any): boolean
	if session.spinIn > 0 then
		return false
	end
	session.spinIn = Rules.AFK_ISLAND.spinEvery
	return true
end

-- The "tap to stay" nudge: the visit reached `stay` seconds, near the idle kick.
function Rules.afkIslandStay(session: any): boolean
	return session.elapsed >= Rules.AFK_ISLAND.stay
end

-- Gust Hour, the timed event: the first `lasts` seconds of every UTC hour add `boost` to the
-- "event" multiplier for training. The banner counts down to its end or its next start
-- (events only; nothing on a purchase ever counts down).
Rules.GUST = { every = 3600, lasts = 600, boost = 1 }
Rules.EVENT_RIBBON = 8 -- seconds the event ribbon reads on top after it changes, then it hides

-- The event ribbon's clock (#1562): it counts only the seconds the ribbon was the top toast,
-- so a raid countdown above it (both start on the hour) never uses up its EVENT_RIBBON. A new
-- key (the event starting or ending) restarts it; returns the clock, whether to show, and
-- whether the key is new (the HUD clears the old toast then, so a dismissed preview never
-- keeps the launch ribbon hidden).
export type RibbonClock = { key: string, seen: number, at: number }
function Rules.ribbonClock(
	clock: RibbonClock?,
	key: string,
	now: number,
	onTop: boolean
): (RibbonClock, boolean, boolean)
	local seen, fresh = 0, not clock or clock.key ~= key
	if not fresh then
		seen = (clock :: RibbonClock).seen + (if onTop then now - (clock :: RibbonClock).at else 0)
	end
	return { key = key, seen = seen, at = now }, seen < Rules.EVENT_RIBBON, fresh
end
Rules.ZONE_ROUTE = false -- the zone bar as the #1205 kite route; off: one continuous bar (Persia, 12-26)
Rules.EVENT_TEXT = { on = "Gust Hour! x%d %s for %d:%02d", soon = "Next Gust Hour in %d min" }
-- The Tempest weekend event's HUD strings (#981): a short name for the notice line (the
-- spec's full name is card-sized), countdown formats, and the raid's warn/on lines.
Rules.TEMPEST_TEXT = {
	short = "Iron Tempest",
	warn = "Sovereign raid in %d:%02d",
	raid = "Raid on: %d:%02d",
	shields = " · %d shields",
	pity = "Every %dth hatch: %s or rarer",
	tab = "⚡ Tempest",
	left = "Ends in %dd %02d:%02d",
	hatch = "%d Heroic hatch",
	title = '"%s" title',
	hat = "the %s hat",
	boost = "×%d Breeze %d min",
	kite = "%s ×%s", -- an event kite's Shop row: its name and bonus
	equip = "Equip",
	flying = "Flying",
	icons = {
		glideChunk = "🧩",
		earnEvent = "⚡",
		beacons = "🗼",
		shields = "🛡️",
		raidWin = "👑",
	},
}

-- An event.quests step can pay several of currency, hatch, title, hat and a {mult, minutes}
-- boost at once; the card lists them all ("2,000 Static + \"Sky Stitcher\" title"). `words`
-- names them for another event (#1017: its own hatch, and `income` minutes); Tempest's default.
function Rules.eventReward(reward: any, words: any?): string
	local text = words or Rules.TEMPEST_TEXT
	local parts = {}
	if reward.currency then
		table.insert(parts, `{Rules.abbreviate(reward.amount or 0)} {reward.currency}`)
	end
	if reward.income then
		table.insert(parts, string.format(text.income, reward.income))
	end
	if reward.hatch then
		table.insert(parts, string.format(text.hatch, reward.hatch))
	end
	if reward.title then
		table.insert(parts, string.format(text.title, reward.title))
	end
	if reward.hat then
		table.insert(parts, string.format(text.hat, (string.gsub(reward.hat, "_", " "))))
	end
	if reward.boost then
		table.insert(
			parts,
			string.format(text.boost, reward.boost.mult or 0, reward.boost.minutes or 0)
		)
	end
	return table.concat(parts, " + ")
end

-- Whether Gust Hour runs at `now`, and the seconds until it starts or ends.
function Rules.gust(now: number): (boolean, number)
	local into = now % Rules.GUST.every
	if into < Rules.GUST.lasts then
		return true, Rules.GUST.lasts - into
	end
	return false, Rules.GUST.every - into
end

-- Breeze Rush (#846): a timed race for the most server-confirmed train-currency gains. A
-- round's scores live only for its window: { [player] = { total, at } }, where `at` is when
-- that total was last increased, so a tie goes to whoever reached it first. Offline
-- earnings never count (they grant under the "Offline" reason, not through a gain site).
Rules.RUSH = {
	every = 1800, -- a 5-minute round every 30 minutes, like Gust Hour's spot on the clock
	window = 300,
	perk = { name = "Gale-Head Aura", boost = 1, lasts = 600 }, -- an original absurd x2 crown
}
Rules.RUSH_TEXT = {
	on = "Breeze Rush! %d:%02d to earn the most %s",
	soon = "Next Breeze Rush in %d min",
	won = "%s wins Breeze Rush with %s %s!",
	you = "You won Breeze Rush! %s for %d min!",
}

-- The schedule `config.event` overrides; the spec fills it, Config-only callers get defaults.
function Rules.rushEvent(config: any): any
	local event = (config :: any).event or {}
	return {
		every = event.every or Rules.RUSH.every,
		window = event.window or Rules.RUSH.window,
		perk = event.perk or Rules.RUSH.perk,
	}
end

-- Whether a round runs at `now`, and the seconds until it ends or the next starts.
function Rules.rush(config: any, now: number): (boolean, number)
	local event = Rules.rushEvent(config)
	local into = now % event.every
	if into < event.window then
		return true, event.window - into
	end
	return false, event.every - into
end

-- One confirmed gain during a round: the total grows and `at` moves to the last increase.
function Rules.rushEarned(scores: { [any]: any }, player: any, amount: number, at: number)
	local row = scores[player] or { total = 0, at = 0 }
	row.total, row.at = row.total + amount, at
	scores[player] = row
end

-- The standings best-first: total descending, then earliest `at` (the tie-break).
function Rules.rushBoard(scores: { [any]: any }): { any }
	local board = {}
	for player, row in scores do
		table.insert(board, { player = player, total = row.total, at = row.at })
	end
	table.sort(board, function(a, b)
		if a.total ~= b.total then
			return a.total > b.total
		end
		return a.at < b.at
	end)
	return board
end

-- The round winner: the board's head, or nil when nobody scored.
function Rules.rushWinner(scores: { [any]: any }): any
	local board = Rules.rushBoard(scores)
	return board[1] and board[1].player
end

-- The winner's perk while it holds: `save.rushPerk = { name, expires }` survives a rejoin.
function Rules.rushPerk(save: any, now: number): any
	local perk = save and save.rushPerk
	if type(perk) == "table" and (perk.expires or 0) > now then
		return perk
	end
	return nil
end

-- The countdown banner for the notice line (RUSH_TEXT): running, else next start.
function Rules.rushBanner(config: any, now: number): string
	local on, left = Rules.rush(config, now)
	if on then
		return string.format(Rules.RUSH_TEXT.on, left // 60, left % 60, config.train.currency)
	end
	return string.format(Rules.RUSH_TEXT.soon, math.ceil(left / 60))
end

-- Mini-games (#888): the Storm Piñata opens on a shared server clock for `window` seconds each
-- `every`; its pot splits into `orbs` equal pays. The Sky Obby's chest is a per-player cooldown
-- per zone. `pot`/`reward` count un-multiplied trains — the server's gain path scales them.
Rules.PINATA_TEXT =
	{ name = "Storm Piñata", left = "Storm Piñata: hit it %d more times", burst = "%s burst!" }
Rules.OBBY = { chest = "ObbyChest", label = "Obby Chest" }
-- Kite Race (#888): the lobby opens `lobby` seconds before each `every` boundary and the
-- round starts on it; the podium pays `prizes` (finishing order) in `currency`.
-- Tangle duel text (#852 G), one table so it can be translated (#156).
Rules.TANGLE_TEXT = {
	start = "Tangled with %s!",
	tap = "Tap when it's centred!",
	won = "You won the tangle! +%d",
	lost = "%s won the tangle",
	tie = "Untangled: a draw",
}
Rules.RACE_TEXT = {
	title = "Kite Race",
	lobby = "Race in %ds",
	go = "GO!",
	podium = { "1st", "2nd", "3rd" },
	place = "#%d of %d",
	progress = "%d/%d",
	win = "%s · +%d %s", -- podium label, prize, currency
	slow = "Ouch!",
	boost = "Boost!",
}
function Rules.race(config: any, now: number): (boolean, number)
	local race = Rules.minigames(config).race
	if not race then
		return false, 0
	end
	local into = now % race.every
	return into >= race.every - race.lobby, race.every - into
end
function Rules.racePrizes(config: any): { any }
	local race = Rules.minigames(config).race or {}
	return { prizes = race.prizes or { 25, 15, 10 }, currency = race.currency }
end
function Rules.minigames(config: any): any
	return config.minigames or {}
end
-- Whether the piñata is up and the seconds until the next round (like Rules.rush's clock).
function Rules.pinata(config: any, now: number): (boolean, number)
	local pinata = Rules.minigames(config).pinata
	if not pinata then
		return false, 0
	end
	local into = now % pinata.every
	return into < pinata.window, pinata.every - into
end
-- The hits a burst takes: `hits` is the target for a `players`-strong server (10 by
-- default). The round's HP scales with who's online when the window opens, but never
-- drops below one player's share, so a solo server can still burst it — like the raid's
-- `raidShields`, which also sizes the round at spawn.
function Rules.pinataHits(config: any, players: number?): number
	local pinata = Rules.minigames(config).pinata or {}
	local hits, base = pinata.hits or 150, math.max(1, pinata.players or 10)
	if not players then
		return hits
	end
	return math.max(math.ceil(hits / base), math.ceil(hits * players / base))
end
function Rules.pinataOrb(config: any): number
	local pinata = Rules.minigames(config).pinata or {}
	return math.max(1, math.floor((pinata.pot or 90) / (pinata.orbs or 30))) -- spec defaults
end
-- The obby chest's pay and the seconds a player still waits on this zone's chest (0 = ready).
-- 120: the climb is 3x longer (21 checkpoints, was 7; #1756 O3), so the pay is 3x the old 40.
function Rules.obbyReward(config: any): number
	return (Rules.minigames(config).obby or {}).reward or 120
end
function Rules.obbyLeft(data: any, config: any, zone: string, now: number): number
	local cooldown = (Rules.minigames(config).obby or {}).cooldown or 600
	local last = ((data or {}).obby or {})[zone] or 0
	return math.max(0, last + cooldown - now)
end
-- Gust Catch (#888): `stars` stars rain for `window` seconds each `every`; a caught star pays
-- `pay` un-multiplied trains through the gain path, and the window total feeds the leaderboard.
Rules.CATCH_TEXT = { name = "Gust Catch", left = "%ds", caught = "%d stars" }
-- The way home from the AFK island or an event place: the place the player came from when
-- it is this game's Dev place (a Dev tester stays on Dev), else the Live start place.
function Rules.homePlace(config: any, sourcePlaceId: number?): number?
	local publish = config.publish
	if not publish then
		return nil
	end
	if sourcePlaceId and sourcePlaceId == publish.devPlaceId then
		return publish.devPlaceId
	end
	return publish.livePlaceId
end
-- Limited-time event (#981): whether it runs now and the seconds left (or until it starts).
-- `devAlways` keeps it on in the Dev place so it can be played before the real window.
function Rules.event(config: any, now: number, placeId: number?): (boolean, number)
	local event = config.event
	if not event then
		return false, 0
	end
	local dev = config.publish and placeId == config.publish.devPlaceId
	-- An event's own place (#1017) runs it whenever it is open: only its portal lets players in.
	local own = event.place and placeId and placeId == Rules.eventPlaceId(config, event.place)
	if (event.devAlways and dev) or own then
		return true, math.max(0, event.ends - now)
	end
	if now < event.starts then
		return false, event.starts - now
	end
	return now < event.ends, math.max(0, event.ends - now)
end
-- The flat event currency one gameplay beat earns while the event runs (#981): the spec's
-- event.earn `perTap` per Train tap, `pinataHit` per piñata click, `pinataBreak` per burst.
function Rules.eventStatic(config: any, kind: string, now: number, placeId: number?): number
	local earn = (config.event or {}).earn or {}
	return if Rules.event(config, now, placeId) then earn[kind] or 0 else 0
end
-- The event's boss raid clock: "warn" for `warn` seconds before each raid, "on" for `length`,
-- otherwise "off"; with the seconds until the phase changes.
function Rules.raid(config: any, now: number): (string, number)
	local raid = (config.event or {}).raid
	if not raid then
		return "off", 0
	end
	local into = now % raid.every
	if into < raid.length then
		return "on", raid.length - into
	end
	local untilNext = raid.every - into
	if untilNext <= (raid.warn or 0) then
		return "warn", untilNext
	end
	return "off", untilNext - (raid.warn or 0)
end
-- Shields a raid starts with: `shields` plus `perPlayer` for each player in the server.
function Rules.raidShields(config: any, players: number): number
	local raid = (config.event or {}).raid or {}
	return (raid.shields or 3) + (raid.perPlayer or 2) * players
end
-- The Spice-Breeze Awakening (#1017): further events in the spec's `events` list, each played in
-- its own place. A view swaps one in as `config.event`, so the event modules (EventQuests,
-- EventKites, EventEgg, CritterEgg) run it unchanged.
Rules.DUNE_TEXT = {
	portal = "Swirling Sand-Portal",
	go = "Ride the sand",
	soon = "Opens soon",
	spice = "%s Spice", -- the chilli is #1194 icon art
	train = "Train",
	back = "Back to Kite Rush",
	backShort = "Kite Rush",
	backSure = "Leave? ✓",
	wurmHow = "Glide through the glowing rings!",
	rideMe = "⬆ Ride me!",
	hit = "-%d",
	thermal = "Spice-Wind! +%d Spice",
	chest = "Mesa chest! +%d Spice",
	mesa = "Mesa chest",
	npcMark = "❗",
	chestWait = "Already claimed! Back in %s",
	chestBack = "✓ Claimed · back in %s",
	tremor = "Wurm-Tremor! Off the sand!",
	hatch = "Hatched a %s!",
	idle = "Mega-Wurm in %d:%02d",
	rumble = "The sand rumbles… %d:%02d",
	erupt = "Mega-Wurm! %d/%d HP · %d:%02d",
	beaten = "The Mega-Wurm is beaten!",
	rings = "Rings %d/%d",
	plate = "PLATE OPEN · %ds",
	plateHit = "×%d",
	star = "★",
	teamKnocks = "Team: %d knocks",
	npc = "The Desert Chosen",
	talk = "Quests",
	quests = "Quests",
	claim = "Claim",
	claimed = "✓",
	close = "X", -- every close is the Shop's red X square (Persia, 12-27); FredokaOne has no ✕
	oddsTitle = "Odds per hatch",
	pityOdds = "Next hatch is guaranteed: %s",
	shop = "Shop",
	odds = "%s %s%% · ×%s power",
	pity = "Every %dth hatch: %s or rarer · %d to go",
	hatchOne = "Hatch 1 · %s",
	hatchThree = "Hatch 3 · %s",
	hatchGo = "Hatch",
	kite = "%s ×%s",
	buy = "Buy",
	equip = "Equip",
	flying = "Flying",
	kitesTitle = "Dune kites",
	tiers = {
		common = "Common",
		rare = "Rare",
		legendary = "Legendary",
		mythic = "Mythic",
		secret = "Secret",
	},
	reward = {
		hatch = "%d Dune hatch",
		income = "%d min of Breeze income",
		title = '"%s" title',
		hat = "the %s hat",
		boost = "×%d Breeze %d min",
	},
	icons = {
		thermals = "🌪️",
		sandGlide = "🪁",
		mesaChests = "🧰",
		earnEvent = "🌶️",
		wurmHits = "🪱",
	},
	defeated = "The Mega-Wurm is beaten! +%d Spice",
	burrowed = "The Mega-Wurm burrowed. +%d Spice",
	open = "Open",
}
-- Spice-Wind thermals: gliding inside a column (within `radius` of its centre, below its top
-- plus `over`) lifts at `lift` studs/s; the server pays a ride once per `gap` s per column.
-- A glider keeps rising `carry` s after it leaves a column (still capped at its top + `over`), so
-- a straight pass at any kite's speed climbs to the mesa it stands beside.
Rules.THERMAL = { lift = 50, over = 12, gap = 8, carry = 1.5 }
-- The lift for one glide frame: `top` is the column the glider is in now (nil for none);
-- `state` remembers the last one. True while it should rise instead of sinking.
function Rules.thermalLift(state: any, top: number?, y: number, now: number): boolean
	if top then
		state.top, state.till = top, now + Rules.THERMAL.carry
	end
	return state.till ~= nil and now <= state.till and y <= state.top + Rules.THERMAL.over
end
-- Gliding as the server sees it (#1017): airborne at kite speed, never a walking-pace jump.
Rules.GLIDE_SPEED = 24 -- studs/s sideways; walking is 16, the smallest kite glides at 36
function Rules.gliding(velocity: any, airborne: boolean): boolean
	return airborne and math.sqrt(velocity.X ^ 2 + velocity.Z ^ 2) >= Rules.GLIDE_SPEED
end
function Rules.inThermal(pos: any, x: number, z: number, top: number, radius: number): boolean
	local dx, dz = pos.X - x, pos.Z - z
	return dx * dx + dz * dz <= radius * radius and pos.Y <= top + Rules.THERMAL.over
end
-- The save fields an event's egg keeps its pity counter and banked questline hatches in. The
-- main event keeps the #981 names; a place event gets its own (eventPity_dune), so a hatch in
-- one event never moves or spends the other's.
function Rules.eventKeys(event: any): (string, string)
	local suffix = if event and event.place then `_{event.place}` else ""
	return `eventPity{suffix}`, `eventHatches{suffix}`
end
-- Every event the spec lists: the main `event` block first, then `events` in order.
function Rules.events(config: any): { any }
	local list = table.clone(config.events or {})
	if config.event and config.event.id then
		table.insert(list, 1, config.event)
	end
	return list
end
-- The config as seen from the event whose `place` is `place`, or nil when no event has it. Its
-- `events` are all the others, the main block included, so Rules.events still lists them all.
function Rules.eventView(config: any, place: string): any?
	for _, event in config.events or {} do
		if event.place == place then
			local others = Rules.events(config)
			table.remove(others, table.find(others, event))
			return setmetatable({ event = event, events = others }, { __index = config })
		end
	end
	return nil
end
-- The place id `publish.eventPlaceIds[place]` names, or nil while it is left out or 0.
function Rules.eventPlaceId(config: any, place: string): number?
	local id = ((config.publish or {}).eventPlaceIds or {})[place]
	return if type(id) == "number" and id > 0 then id else nil
end
-- The Mega-Wurm's shared clock: "rumble" for `warn` s at the top of every `every`, then "erupt"
-- for `length`, otherwise "idle"; with the seconds until the phase changes.
function Rules.wurm(event: any, now: number): (string, number)
	local wurm = event and event.wurm
	if not wurm then
		return "idle", 0
	end
	local into = now % wurm.every
	if into < wurm.warn then
		return "rumble", wurm.warn - into
	elseif into < wurm.warn + wurm.length then
		return "erupt", wurm.warn + wurm.length - into
	end
	return "idle", wurm.every - into
end
-- The Wurm's HP for an eruption: `hp` plus `perPlayer` for each player in the server.
function Rules.wurmHp(event: any, players: number): number
	return (event.wurm.hp or 20) + (event.wurm.perPlayer or 8) * players
end
-- One player's eruption pay: (Spice, minutes of their own Breeze income). A beaten Wurm pays
-- hitters `win` + `perHit` per hit (up to `hitCap`) and `winMinutes`, and the rest `survive`;
-- a burrowed one pays hitters half and the rest nothing.
function Rules.wurmReward(event: any, hits: number, won: boolean): (number, number)
	local wurm = event.wurm
	if hits <= 0 then
		return if won then wurm.survive or 0 else 0, 0
	end
	local spice = (wurm.win or 0) + (wurm.perHit or 0) * math.min(hits, wurm.hitCap or hits)
	local minutes = wurm.winMinutes or 0
	return if won then spice else spice // 2, if won then minutes else minutes / 2
end
-- A ring pass counts while gliding, within `reach` studs of the ring's centre, and once per
-- `cooldown` seconds per ring per player (`last` is that ring's previous hit, nil for none).
function Rules.wurmRingHit(
	event: any,
	gliding: boolean,
	distance: number,
	last: number?,
	now: number
)
	local wurm = event.wurm
	return gliding
		and distance <= (wurm.reach or 8)
		and (last == nil or now - last >= (wurm.cooldown or 3))
end

-- Whether stars are falling and the seconds until the next window (same clock as the piñata).
function Rules.gustCatch(config: any, now: number): (boolean, number)
	local gust = Rules.minigames(config).gust
	if not gust then
		return false, 0
	end
	local into = now % gust.every
	return into < gust.window, gust.every - into
end
function Rules.starPay(config: any): number
	return (Rules.minigames(config).gust or {}).pay or 8
end
function Rules.starCount(config: any): number
	return (Rules.minigames(config).gust or {}).stars or 120
end

-- The live event schedule around `now` in framework LiveEvents form: this hour's and the next
-- hour's Gust Hour, plus a +50% weekend breeze (Saturday and Sunday, UTC) as a D7 reason to
-- come back. `LiveEvents` is the framework module (passed in so Rules stays require-free).
Rules.WEEKEND_BOOST = 0.5
function Rules.schedule(LiveEvents: any, now: number): { any }
	local every, lasts = Rules.GUST.every, Rules.GUST.lasts
	local hour = now - now % every
	local events = LiveEvents.weekends(now - 7 * 86400, 2, Rules.WEEKEND_BOOST)
	for _, start in { hour, hour + every } do
		local event = {
			id = `gust{start}`,
			startsAt = start,
			endsAt = start + lasts,
			boost = Rules.GUST.boost,
		}
		table.insert(events, event)
	end
	return events
end

-- The "event" source bonuses for training at `now`, through LiveEvents.
function Rules.eventBonuses(LiveEvents: any, now: number): { number }
	return LiveEvents.boosts(Rules.schedule(LiveEvents, now), now)
end

-- The "event" source bonus for training at `now`.
function Rules.gustBonus(now: number): number
	return if Rules.gust(now) then Rules.GUST.boost else 0
end

function Rules.gustBanner(config: any, now: number): string
	local on, left = Rules.gust(now)
	if on then
		local x, currency = 1 + Rules.GUST.boost, config.train.currency
		return string.format(Rules.EVENT_TEXT.on, x, currency, left // 60, left % 60)
	end
	return string.format(Rules.EVENT_TEXT.soon, math.ceil(left / 60))
end

-- Codes (#843): `config.codes` entries `{ code, reward, expires? }` redeem once per
-- save; the Codes row's RemoteFunction rate-limits attempts at CODE_ATTEMPTS a window.
Rules.CODE_ATTEMPTS = 5
Rules.CODE_WINDOW = 60

-- A typed code, normalized for matching: trimmed and case-insensitive.
local function canon(input: any): string?
	if type(input) ~= "string" then
		return nil
	end
	local code = string.upper((string.gsub(input, "^%s*(.-)%s*$", "%1")))
	return if code == "" then nil else code
end

-- The config entry matching a typed code (or nil — the server's reply stays generic).
function Rules.code(config: any, input: any): any?
	local want = canon(input)
	for _, entry in config.codes or {} do
		if canon(entry.code) == want then
			return entry
		end
	end
	return nil
end

-- Redeem `input` for `data` at UTC `now`: the reward on success, a message for the
-- Codes row either way, and its CodeDesk `kind`. Marks `data.redeemed` before returning so retries refuse.
function Rules.redeem(config: any, data: any, input: any, now: number): { [string]: any }
	local entry = Rules.code(config, input)
	if not entry then
		return { ok = false, kind = "unknown", message = "That code doesn't work here." }
	end
	local id = canon(entry.code) :: string
	if entry.expires and now >= entry.expires then
		return { ok = false, kind = "expired", message = "That code has expired." }
	end
	if (data.redeemed or {})[id] then
		return { ok = false, kind = "used", message = "You already used that code." }
	end
	data.redeemed = data.redeemed or {}
	data.redeemed[id] = true
	return { ok = true, kind = "ok", message = "Code accepted!", reward = entry.reward }
end

-- Save migrations: v2 added the daily streak (unclaimed) and lastSeen (unknown, so no
-- offline earnings on the first v2 join); v3 the training upgrade level; v4 redeemed; v5 the
-- Kite Workshop's parts and crafted kites (#852); v6 the minigame tutorials done (#1611);
-- v7 the per-minigame stats (shared/MinigameStats, #1756); v8 the Sky Atlas (server/AtlasServer);
-- v9 the farthest generated zone bought (`reach`, shared/ZoneGen, #1756); v10 the Sky Race's
-- per-track best laps on the map-wide courses and the last Track of the Day finished (#1756).
-- v11 the per-zone first-arrival marks (the name card plays once per zone, #1756).
Rules.migrations = {
	[1] = function(data: any): any
		data.daily = data.daily or { day = -2, streak = 0 }
		data.lastSeen = data.lastSeen or 0
		return data
	end,
	[2] = function(data: any): any -- v3: training upgrades, none bought yet
		data.upgrade = data.upgrade or 0
		return data
	end,
	[3] = function(data: any): any -- v4: redeem codes, none used yet
		data.redeemed = data.redeemed or {}
		return data
	end,
	[4] = function(data: any): any -- v5: Kite Workshop, no parts or kites yet
		data.parts, data.kites = data.parts or {}, data.kites or {}
		return data
	end,
	[5] = function(data: any): any -- v6: no minigame tutorial finished yet
		data.tutorials = data.tutorials or {}
		return data
	end,
	[6] = function(data: any): any -- v7: no minigame played yet
		data.minigames = data.minigames or {}
		return data
	end,
	[7] = function(data: any): any -- v8: on the Sky Atlas's first level, no stars yet
		data.atlas = data.atlas or { at = 1, stars = {} }
		return data
	end,
	[8] = function(data: any): any -- v9: no generated zone bought yet
		data.reach = data.reach or 0
		return data
	end,
	[9] = function(data: any): any -- v10: no lap on the map-wide courses, no daily raced
		data.raceLaps, data.raceDaily = data.raceLaps or {}, data.raceDaily or -1
		return data
	end,
	[10] = function(data: any): any -- v11: no zone arrival seen yet
		data.zoneVisits = data.zoneVisits or {}
		return data
	end,
}

-- Game feel for an inventory sync: each pet in `after` but not `before` with its feedback
-- kind, "wow" for the rarest rarity of its egg (the slow, loud reveal) and "reward" for the rest.
function Rules.hatchFeel(config: any, before: { [string]: any }, after: { [string]: any }): { any }
	local feel = {}
	for uid, item in after do
		if not before[uid] then
			local pet = Rules.pet(config, item.id)
			local rarities = pet and Rules.eggPool(config, pet.zone or config.zones[1].id).rarities
			local rarest = rarities and rarities[#rarities].name
			local kind = if pet and pet.rarity == rarest then "wow" else "reward"
			table.insert(feel, { uid = uid, name = Rules.petName(config, item.id), kind = kind })
		end
	end
	return feel
end

-- The RewardFx toast event for a hatch (framework RewardFx.toast drops the common ones).
function Rules.hatchToast(config: any, playerName: string, petId: string): any
	local pet = Rules.pet(config, petId)
	return {
		player = playerName,
		item = Rules.petName(config, petId),
		rarity = pet and pet.rarity or "",
		id = petId, -- the banner draws its PetMeshes model
	}
end

-- Defaults for a new save, derived from the config.
function Rules.defaults(config: any): { [string]: any }
	local currencies = {}
	for _, currency in config.currencies do
		currencies[currency] = 0
	end
	return {
		currencies = currencies,
		zones = {},
		zoneVisits = {},
		rebirths = 0,
		inventory = {},
		nextUid = 0,
		daily = { day = -2, streak = 0 },
		lastSeen = 0,
		upgrade = 0,
		redeemed = {},
		parts = {},
		kites = {},
		tutorials = {}, -- shared/Tutorials: minigame ids whose guided first run is done (#1611)
		minigames = {}, -- shared/MinigameStats: best, stars, xp and level per minigame (#1756)
		atlas = { at = 1, stars = {} }, -- server/AtlasServer: the next unplayed level, best stars
		reach = 0, -- the farthest generated zone bought (shared/ZoneGen, #1756); 0: none
		raceLaps = {}, -- shared/RaceGhost: best lap seconds per Sky Race track id (#1756)
		raceDaily = -1, -- the UTC day of the last Track of the Day finished (RaceTrackGen.pick)
	}
end

Rules.REVIVE_REFUND = 600 -- seconds of income: the Breeze Crate's grant

-- Paid timed boosts (2× Breeze 15m, 2× Luck 15m): data.boostUntil[name] is the unix second the
-- boost ends; buying more while one runs adds its seconds on top. Worth +1 while it lasts.
function Rules.addBoost(data: any, name: string, seconds: number, now: number)
	data.boostUntil = data.boostUntil or {}
	data.boostUntil[name] = math.max(now, data.boostUntil[name] or 0) + seconds
end
function Rules.boostLeft(data: any, name: string, now: number): number
	local untilAt = data.boostUntil and data.boostUntil[name]
	return if untilAt then math.max(0, untilAt - now) else 0
end

-- Playtime gifts (#888, spec `playtime`, optional: read untyped): a grid of slots that open at
-- `at` minutes of this session; each pays its reward once a session. The session's state is
-- server-only, { started = server seconds, claimed = { [slot] = true } }: GiftSync sends the
-- HUD { started, claimed = { slot, ... } } (Gifts.view, also the GiftsStarted / GiftsClaimed
-- attributes), counted down from workspace:GetServerTimeNow(); ClaimGift(slot) is the intent.
-- A reward is { trains } (Breeze through the gain path), { currency, amount }, { boost,
-- minutes }, { spin } (extra wheel spins) or { pet } (an `exclusive` critter).
function Rules.gifts(config: any): { any }
	return ((config :: any).playtime or {}).gifts or {}
end
function Rules.giftSession(now: number): any
	return { started = now, claimed = {} }
end
-- Seconds until `slot` opens (0 = open), nil for no such slot.
function Rules.giftLeft(config: any, session: any, slot: number, now: number): number?
	local gift = Rules.gifts(config)[slot]
	return gift and math.max(0, session.started + gift.at * 60 - now)
end
-- Claims an open, unclaimed slot: its reward, else nil.
function Rules.claimGift(config: any, session: any, slot: number, now: number): any?
	if session.claimed[slot] or Rules.giftLeft(config, session, slot, now) ~= 0 then
		return nil
	end
	session.claimed[slot] = true
	return Rules.gifts(config)[slot].reward
end

-- Spawn boards (#888): the friend-multiplier sign, the top-3 statues (the rebirth board's
-- podium) and the next-update countdown (spec `nextUpdate`, optional: read untyped). The
-- server writes the board text; it also sets workspace attributes NextUpdateAt (unix second)
-- and NextUpdateEvent (the Experience Event id, when the spec names one) and parents a
-- ProximityPrompt named NotifyMe to the board: the client answers its PromptTriggered with
-- SocialService:PromptRSVPToEventAsync(NextUpdateEvent), which only a client may call.
Rules.BOARD_TEXT = {
	friend = "+%s%% %s for each friend in this server (up to %d)",
	update = "Next update: %s",
	out = "Out now!",
	notify = "Notify Me",
	statue = "#%d %s",
}
function Rules.nextUpdate(config: any): any?
	return (config :: any).nextUpdate
end
-- Time left to `at`: "2d 03:04:05", "03:04:05", or Rules.BOARD_TEXT.out once it has passed.
function Rules.countdown(at: number, now: number): string
	local left = math.floor(at - now)
	if left <= 0 then
		return Rules.BOARD_TEXT.out
	end
	local clock = string.format("%02d:%02d:%02d", left // 3600 % 24, left // 60 % 60, left % 60)
	return if left >= 86400 then `{left // 86400}d {clock}` else clock
end
-- The friend sign's text, nil when the spec has no friend bonus.
function Rules.friendSign(config: any): string?
	local bonus = config.social and config.social.friendBonus
	if not bonus then
		return nil
	end
	-- The exact percentage: 0.1 reads "10", 0.005 reads "0.5" (never rounded to a whole one).
	local each = string.format("%.4f", bonus.perFriend * 100):gsub("%.?0+$", "")
	return string.format(Rules.BOARD_TEXT.friend, each, config.train.currency, bonus.maxFriends)
end
-- The podium: the board's first three entries by rank, for the three statues.
function Rules.podium(entries: { any }): { any }
	local top = {}
	for _, entry in entries do
		if entry.rank >= 1 and entry.rank <= 3 then
			top[entry.rank] = entry
		end
	end
	return top
end

-- The streak gift (#888, spec `streakGift`, optional: read untyped): the exclusive pet a save
-- earns once on reaching streak `day`. Marks the save and returns the pet id, else nil.
function Rules.streakGift(config: any, data: any, streak: number): string?
	local gift = (config :: any).streakGift
	if not gift or streak < gift.day or data.streakGift then
		return nil
	end
	data.streakGift = true
	return gift.pet
end
-- Grants the streak gift into `inventory`: the pet id once it lands, else nil. A full
-- inventory unmarks the save, so the next day's claim tries again.
function Rules.grantStreakGift(config: any, inventory: any, data: any, streak: number): string?
	local pet = Rules.streakGift(config, data, streak)
	if pet and not inventory:add(data, pet) then
		data.streakGift = nil
		return nil
	end
	return pet
end

-- Spawn perks (#888, spec `spawn`, optional: read untyped). Both grant a timed boost through
-- Rules.addBoost, so the gain and hatch paths already count them (+1 while it lasts). The server
-- publishes two attributes for the HUD: SpawnOrb (seconds until the orb is ready, 0 = ready)
-- and PotionPrice (0 = the free pour; else the refill amount in spawn.potion.refill.currency).
Rules.SPAWN_TEXT = {
	grab = "Grab",
	drink = "Drink",
	free = "Free",
	ready = "Ready in %ds",
	price = "%s (first free, then %d %s)", -- the stand's prompt states the refill price
}
function Rules.spawnPerks(config: any): any?
	return (config :: any).spawn
end
-- Seconds until `data` may take the orb again (0 = ready); data.spawnOrb is when it last did.
function Rules.orbLeft(config: any, data: any, now: number): number
	local orb = (Rules.spawnPerks(config) or {}).orb
	local last = data.spawnOrb
	return if orb and last then math.max(0, last + orb.cooldown - now) else 0
end
function Rules.takeOrb(config: any, data: any, now: number): boolean
	local orb = (Rules.spawnPerks(config) or {}).orb
	if not orb or Rules.orbLeft(config, data, now) > 0 then
		return false
	end
	data.spawnOrb = now
	Rules.addBoost(data, orb.boost, orb.seconds, now)
	return true
end
-- The next pour's price: 0 for a save's first (data.potions counts pours), else the refill.
function Rules.potionPrice(config: any, data: any): number
	local potion = (Rules.spawnPerks(config) or {}).potion
	return if potion and (data.potions or 0) > 0 then potion.refill.amount else 0
end
function Rules.drinkPotion(config: any, economy: any, owner: any, data: any, now: number): boolean
	local potion = (Rules.spawnPerks(config) or {}).potion
	if not potion then
		return false
	end
	local price = Rules.potionPrice(config, data)
	if price > 0 then
		local delta = { currency = potion.refill.currency, amount = -price, reason = "Shop" }
		if not economy:apply(owner, data, delta) then
			return false
		end
	end
	data.potions = (data.potions or 0) + 1
	Rules.addBoost(data, potion.boost, potion.seconds, now)
	return true
end

-- Breeze Crate: `seconds` of the player's per-second income (the offline/raid income rule).
function Rules.crate(seconds: number, perSecond: number): number
	return math.floor(seconds * perSecond)
end

-- Action product handlers for Monetization (#3, #888): Receipts runs them with the save it
-- records the purchase in, so they are pure and never yield. `spinDay` is the server's UTC
-- day index; the live side-effects (attributes) are wrapped on the server side. `live` holds
-- the server's non-yielding hooks: `now`, `income(player)` (train currency a second, cached),
-- `raidOn()` and `pay(player, data, currency, amount)`; each has a plain default for specs.
function Rules.actions(
	config: any,
	spinDay: (() -> number)?,
	live: any?
): { [string]: (any, any, any) -> boolean }
	local day = if spinDay then spinDay() else 0
	local hooks: any = live or {}
	local function now(): number
		return if hooks.now then hooks.now() else os.time()
	end
	local function pay(player: any, data: any, currency: string, amount: number): boolean
		if hooks.pay then
			return hooks.pay(player, data, currency, amount)
		end
		-- Economy.applyAll's gate for this direct write: a non-finite balance (an inf
		-- crate priced off an inf income) never lands in the save as JSON null.
		local balance = (data.currencies[currency] or 0) + amount
		if balance ~= balance or math.abs(balance) == math.huge then
			return false
		end
		data.currencies[currency] = balance
		return true
	end
	local function crate(player: any, data: any, seconds: number): boolean
		local perSecond = if hooks.income
			then hooks.income(player)
			else Rules.OFFLINE.trainsPerSecond
		return pay(
			player,
			data,
			config.train.currency,
			math.max(1, Rules.crate(seconds, perSecond))
		)
	end
	return {
		boost = function(_, data, product)
			Rules.addBoost(data, product.grant.boost, product.grant.seconds, now())
			return true
		end,
		crate = function(player, data, product)
			return crate(player, data, product.grant.seconds)
		end,
		-- Raid Revive is sold only during a raid; one bought outside one (the raid ended while
		-- the prompt was open) is refunded as a Breeze Crate's 600 s, never lost or retried.
		raidRevive = function(player, data)
			if hooks.raidOn and hooks.raidOn() then
				return true -- the server puts the player back on the deck (RaidServer.revive)
			end
			return crate(player, data, Rules.REVIVE_REFUND)
		end,
		-- Skip the Wait (#888): the whole server's next MEGA HURRICANE starts now (`live`
		-- hook skipHurricane, which never yields and says whether a storm took it); bought
		-- mid-storm it queues one more. Where no storm runs it is a Breeze Crate's refund.
		skipHurricane = function(player, data)
			if hooks.skipHurricane and hooks.skipHurricane() then
				return true
			end
			return crate(player, data, Rules.REVIVE_REFUND)
		end,
		-- Extra Spin: a Robux spin banks as paid and ignores the timer cap. Legacy saves stay
		-- in their old shape here; SpinBank migrates them on its next read.
		extraSpin = function(_, data, product)
			local count = (product and product.grant and product.grant.spins) or 1
			local spin = data.spin
			if spin and spin.bank ~= nil then
				spin.bank += count
				spin.paid = (spin.paid or 0) + count
			else
				spin = spin or { day = day, played = 0, used = 0, extra = 0 }
				spin.extra = (spin.extra or 0) + count
				data.spin = spin
			end
			return true
		end,
	}
end

-- The Rebirth card's ladder labels (#976): one line per spec `rebirth.perks` rung.
function Rules.perkLine(rung: any): string
	local amount = rung.amount or 1
	if rung.perk == "critterSlot" then
		return `+{amount} critter slot{if amount == 1 then "" else "s"}`
	elseif rung.perk == "autoTrain" then
		return "Auto-train"
	elseif rung.perk == "eggLuck" then
		return `+{math.floor(amount * 100)}% hatch luck`
	elseif rung.perk == "kiteTrail" then
		return "Kite trail"
	elseif rung.perk == "dailySpin" then
		return `+{amount} daily spin{if amount == 1 then "" else "s"}`
	elseif rung.perk == "goldenBreeze" then
		return "Golden Breeze"
	elseif rung.perk == "cosmicRebirth" then
		return "Cosmic Rebirth"
	elseif rung.perk == "title" then
		return rung.name or "A new title"
	end
	return tostring(rung.perk)
end

return Rules
