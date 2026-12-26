--!strict
-- Pure tame rules: which creatures spawn in a zone, the taming meter, tame attempts and the
-- roster, bond and zones. data.roster[uid] = { id, bond, following? } per tamed creature.
-- Shared by server and client (the client only uses them for display).

local Rules = {}

-- A zone's spawn table as a Collectibles spec: its creatures, and only the rarities they use
-- (weights kept), so Collectibles.new(Rules.zoneSpec(...)) rolls a zone's wild spawns.
function Rules.zoneSpec(config: any, zoneId: string): any
	local creatures, used = {}, {}
	for _, creature in config.collection.collectibles do
		if creature.zone == zoneId then
			table.insert(creatures, creature)
			used[creature.rarity] = true
		end
	end
	local rarities = {}
	for _, rarity in config.collection.rarities do
		if used[rarity.name] then
			table.insert(rarities, rarity)
		end
	end
	return { rarities = rarities, collectibles = creatures }
end

-- Free roll sources for the odds gate: each zone's wild spawns.
function Rules.rollSources(config: any): { any }
	local sources = {}
	for _, zone in config.zones do
		local spec = Rules.zoneSpec(config, zone.id)
		table.insert(sources, { name = zone.name, rarities = spec.rarities, paid = false })
	end
	return sources
end

-- Zone `index`'s centre, side by side along X, and how close a player must be to tame.
Rules.REACH = 12
function Rules.zoneOrigin(index: number): { number }
	return { (index - 1) * 120, 0, 0 }
end

-- Meter position in [0, 1] after `elapsed` seconds: a triangle wave, 0 -> 1 -> 0 per period.
function Rules.meter(config: any, elapsed: number): number
	local phase = (elapsed % config.taming.period) / config.taming.period
	return 1 - math.abs(2 * phase - 1)
end

-- Width of the winning band at the top of the meter for a rarity; `bonus` widens it
-- (the faster-taming pass), never past the whole meter.
function Rules.window(config: any, rarity: string, bonus: number): number
	return math.min(1, (config.taming.windows[rarity] or 0) * (1 + bonus))
end

-- Stopping the meter at `elapsed` tames when it is inside the band. The meter moves at a
-- steady speed, so a stop at a random moment wins with probability Rules.window.
function Rules.stops(config: any, rarity: string, elapsed: number, bonus: number): boolean
	local window = Rules.window(config, rarity, bonus)
	return window > 0 and Rules.meter(config, elapsed) >= 1 - window
end

-- Owned pass perks (`owns(passId)`): extra roster slots and the taming window bonus.
function Rules.perks(config: any, owns: (passId: number) -> boolean): (number, number)
	local slots, bonus = 0, 0
	for _, pass in config.monetization.passes do
		if owns(pass.id) then
			slots += pass.perk.rosterSlots or 0
			bonus += pass.perk.tameBonus or 0
		end
	end
	return slots, bonus
end

function Rules.rosterSize(data: any): number
	local count = 0
	for _ in data.roster do
		count += 1
	end
	return count
end

-- One tame attempt on `creature`, its meter stopped `elapsed` seconds after it started
-- (server clock). Refused while the roster is full or during a miss cooldown; a lure, when
-- the player has one, is spent for a sure tame. A miss starts the cooldown, so spamming the
-- remote can't farm tames. Returns the new roster uid.
function Rules.tame(
	config: any,
	data: any,
	creature: any,
	elapsed: number,
	now: number,
	perks: { slots: number, bonus: number }
): (string?, string)
	if Rules.rosterSize(data) >= config.roster.slots + perks.slots then
		return nil, "roster full"
	elseif now < data.cooldownUntil then
		return nil, "cooling down"
	elseif data.lures > 0 then
		data.lures -= 1
	elseif not Rules.stops(config, creature.rarity, elapsed, perks.bonus) then
		data.cooldownUntil = now + config.taming.cooldown
		return nil, "missed"
	end
	data.nextUid += 1
	local uid = `c{data.nextUid}`
	data.roster[uid] = { id = creature.id, bond = 0 }
	return uid, "tamed"
end

-- Seconds between roster copies to the client, and where follower `n` walks, in studs
-- relative to the player (behind them, side by side).
Rules.SYNC_EVERY = 5
function Rules.followOffset(n: number): { number }
	return { (n - 1) % 3 * 4 - 4, 0, 6 + math.floor((n - 1) / 3) * 4 }
end

-- Followers (at most roster.follow) walk with the player and grow their bond.
function Rules.setFollowing(config: any, data: any, uid: string, following: boolean): boolean
	local creature = data.roster[uid]
	if not creature or creature.following == following then
		return false
	end
	if following and #Rules.followers(data) >= config.roster.follow then
		return false
	end
	creature.following = following or nil
	return true
end

-- Following uids, sorted so the order is stable.
function Rules.followers(data: any): { string }
	local uids = {}
	for uid, creature in data.roster do
		if creature.following then
			table.insert(uids, uid)
		end
	end
	table.sort(uids)
	return uids
end

-- Prestige: releasing a max-level creature back to the wild is a permanent blessing, every
-- follower bonds BLESSING faster for each one, and it pays a lure for the next tame. So the
-- loop never ends: tame, bond to max, release, tame rarer.
-- Capped at MAX_BLESSINGS (+200%): uncapped, faster bond means faster releases and the rate
-- compounds without end (the economy sim measured x28 in a day). Past the cap a release still
-- pays its lure.
Rules.BLESSING = 0.1
Rules.MAX_BLESSINGS = 20

function Rules.bondRate(config: any, data: any): number
	local blessings = math.min(data.blessings or 0, Rules.MAX_BLESSINGS)
	return config.bond.perSecond * (1 + Rules.BLESSING * blessings)
end

function Rules.release(config: any, data: any, uid: string): boolean
	local creature = data.roster[uid]
	if not creature or Rules.level(config, creature.bond) < config.bond.maxLevel then
		return false
	end
	data.roster[uid] = nil
	data.blessings += 1
	data.lures += 1
	return true
end

-- `seconds` of following: every follower gains bond.
function Rules.bondTick(config: any, data: any, seconds: number)
	for _, uid in Rules.followers(data) do
		data.roster[uid].bond += Rules.bondRate(config, data) * seconds
	end
end

-- A creature's level from its bond: 1, then one more per bond.perLevel, up to maxLevel.
function Rules.level(config: any, bond: number): number
	return math.min(config.bond.maxLevel, 1 + math.floor(bond / config.bond.perLevel))
end

-- Roster panel line, e.g. "Ember Fox Lv 2 (following)".
function Rules.rosterLabel(config: any, creature: any): string
	local name = creature.id
	for _, known in config.collection.collectibles do
		if known.id == creature.id then
			name = known.name
		end
	end
	local level = Rules.level(config, creature.bond)
	return `{name} Lv {level}{if creature.following then " (following)" else ""}`
end

-- Zones open once the roster's total bond reaches the zone's `bond`.
-- Bond that counts toward zones: the roster's, plus a max-level creature's worth for each
-- release, so releasing (prestige) never locks a zone the player had opened.
function Rules.zoneBond(config: any, roster: any, blessings: number): number
	local total = blessings * (config.bond.maxLevel - 1) * config.bond.perLevel
	for _, creature in roster do
		total += creature.bond
	end
	return total
end

function Rules.canEnter(config: any, data: any, zoneId: string): boolean
	local total = Rules.zoneBond(config, data.roster, data.blessings or 0)
	for _, zone in config.zones do
		if zone.id == zoneId then
			return total >= zone.bond
		end
	end
	return false
end

-- The Taming Lure product's action.
function Rules.grantLure(data: any): boolean
	data.lures += 1
	return true
end

-- Action product handlers for Monetization (#3): Receipts runs them with the save it records
-- the purchase in, so they are pure and never yield.
function Rules.actions(_config: any): { [string]: (any, any, any) -> boolean }
	return {
		lure = function(_, data)
			return Rules.grantLure(data)
		end,
	}
end

-- v1 -> v2 adds lastSeen (overnight bond starts counting from the next visit).
Rules.migrations = {
	[1] = function(data: any): any
		data.lastSeen = 0
		return data
	end,
	-- v2 -> v3 adds blessings (released creatures).
	[2] = function(data: any): any
		data.blessings = 0
		return data
	end,
}

Rules.TEXT = {
	release = "Release",
	stop = "Stop!",
	roster = "Roster",
	zones = "Travel",
	shop = "Shop",
	people = "Trade",
	settings = "Settings",
	daily = "Daily",
	board = "Top",
}
-- The HUD's bottom row, left to right: each button opens its panel and closes the others,
-- except Stop in the middle, which shows while the taming meter runs.
Rules.MENU = { "roster", "zones", "stop", "shop", "people" }

-- Tame results as player text (string table) and their game feel. The miss is the comedy
-- block's funny fail: the creature zooms off.
Rules.OUTCOME = {
	tamed = "%s tamed!",
	missed = "%s zoomed off, cartoon-style! Try again",
	released = "%s ran home happy: your followers bond 10%% faster forever",
	["roster full"] = "Roster full: trade one away or grow your den",
	["cooling down"] = "%s is still dizzy from the last try",
}

function Rules.outcomeText(outcome: string, name: string): string
	return string.format(Rules.OUTCOME[outcome] or "%s", name)
end

-- "wow" for any tame rarer than the commonest rarity, "reward" otherwise, "fail" on a miss.
function Rules.outcomeFeel(config: any, outcome: string, id: string): string?
	if outcome == "missed" then
		return "fail"
	elseif outcome == "released" then
		return "wow"
	elseif outcome ~= "tamed" then
		return nil
	end
	local top, rarity = 0, nil
	for _, r in config.collection.rarities do
		top = math.max(top, r.weight)
	end
	for _, creature in config.collection.collectibles do
		if creature.id == id then
			rarity = creature.rarity
		end
	end
	for _, r in config.collection.rarities do
		if r.name == rarity and r.weight < top then
			return "wow"
		end
	end
	return "reward"
end

-- Defaults for a new save.
function Rules.defaults(): { [string]: any }
	return {
		roster = {},
		nextUid = 0,
		lures = 0,
		cooldownUntil = 0,
		lastSeen = 0,
		blessings = 0,
	}
end

return Rules
