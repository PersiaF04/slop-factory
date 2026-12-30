-- Loads a game spec: YAML -> schema check (field-path errors) -> framework validators
-- (collectibles, products, passes) -> cross-field checks, plus the optional `social` block.
-- Every template also takes the optional fields in common.schema.json (badges, leaderboards).
-- Returns the spec or a list of errors.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Audience = require("./audience")
local AtlasEpisodes = require("../../templates/simulator/src/shared/AtlasEpisodes")
local AvatarFx = require("../../packages/framework/src/AvatarFx")
local Catalogue = require("../../packages/framework/src/Catalogue")
local Collectibles = require("../../packages/framework/src/Collectibles")
local Ladder = require("./ladder")
local LiveEvents = require("../../packages/framework/src/LiveEvents")
local Localization = require("./localization")
local Quests = require("../../packages/framework/src/Quests")
local DiveScore = require("../../templates/simulator/src/shared/DiveScore")
local Enchant = require("../../templates/simulator/src/shared/Enchant")
local Fuse = require("../../templates/simulator/src/shared/Fuse")
local PerkTree = require("../../templates/simulator/src/shared/PerkTree")
local RpgDungeon = require("../../templates/rpg/src/shared/Dungeon")
local Schema = require("./schema")
local SimulatorRules = require("../../templates/simulator/src/shared/Rules")
local SkyJourney = require("../../templates/simulator/src/shared/SkyJourney")
local SkyRings = require("../../templates/simulator/src/shared/SkyRings")
local TangleDuel = require("../../templates/simulator/src/shared/TangleDuel")
local Workshop = require("../../templates/simulator/src/shared/Workshop")
local Style = require("../../packages/framework/src/Style")
local Transform = require("../../packages/framework/src/Transform")

local Spec = {}

-- Every template's spec names the one mechanic that sets the game apart (Roblox penalises
-- near-identical experiences; see docs/decisions.md). Added here so no template can omit it.
local UNIQUE_MECHANIC = { type = "string", minLength = 20 }

-- The optional audience tier any spec may set (tools/factory/audience.luau).
local AUDIENCE = { enum = {} }
for _, tier in Audience.TIERS do
	table.insert(AUDIENCE.enum, tier.id)
end

-- The `promo` clip brief every spec carries (#205), checked as part of each template's schema.
local PROMO = serde.decode("json", fs.readFile("tools/factory/schemas/promo.schema.json"))
-- The `comedy` block (premise, cast flaws, running gags, funny fails) every spec carries (#205).
local COMEDY = serde.decode("json", fs.readFile("tools/factory/schemas/comedy.schema.json"))

-- The optional visual style any spec may set (packages/framework/src/Style.luau).
local STYLE = { enum = Style.NAMES }

-- The optional `social` block any template may add, checked on its own (not a template).
local SOCIAL = serde.decode("json", fs.readFile("tools/factory/schemas/social.schema.json"))

local function schemaFor(template: string): any
	local path = `tools/factory/schemas/{template}.schema.json`
	if not fs.isFile(path) then
		return nil
	end
	local schema = serde.decode("json", fs.readFile(path))
	schema.properties.uniqueMechanic = UNIQUE_MECHANIC
	table.insert(schema.required, "uniqueMechanic")
	schema.properties.audience = AUDIENCE
	schema.properties.style = STYLE
	schema.properties.promo = PROMO
	table.insert(schema.required, "promo")
	schema.properties.comedy = COMEDY
	table.insert(schema.required, "comedy")
	local common = serde.decode("json", fs.readFile("tools/factory/common.schema.json"))
	for key, property in common do
		if key ~= "$comment" then
			schema.properties[key] = property
		end
	end
	-- A badge is earned on a promo moment (#205), `count` times (default 1).
	schema.properties.badges.items.properties.on =
		{ enum = PROMO.properties.moments.items.properties.kind.enum }
	return schema
end

-- The daily streak a game pays in its first currency when its spec leaves `liveops` out.
Spec.STREAK_REWARDS = { 10, 15, 20, 30, 45, 65, 100 }

-- Fills `liveops` defaults (templates with no currency get no default streak), then checks
-- the streak's currency and the event schedule.
local function checkLiveOps(spec: any, errors: { string })
	local liveops = spec.liveops or {}
	local currency = spec.coins or (spec.currencies or {})[1]
	local streak = liveops.streak
	if streak == nil and currency then
		streak = { rewards = table.clone(Spec.STREAK_REWARDS) }
	end
	if streak then
		streak.currency, streak.resetHour = streak.currency or currency, streak.resetHour or 0
		if not table.find(spec.currencies or {}, streak.currency) then
			table.insert(errors, `liveops.streak.currency: unknown currency {streak.currency}`)
		end
	end
	liveops.streak, liveops.events = streak, liveops.events or {}
	for _, message in LiveEvents.validate(liveops.events) do
		table.insert(errors, `liveops.{message}`)
	end
	spec.liveops = liveops
end

-- The optional `event` block (#846, simulator only): a timed earn-race. Missing pieces fall
-- back to a 5-minute round every 30 minutes whose winner keeps a x2 perk for 10 minutes.
local function checkEvent(spec: any, errors: { string })
	if spec.template ~= "simulator" then
		return
	end
	local event = spec.event or {}
	event.every, event.window = event.every or 1800, event.window or 300
	if event.window >= event.every then
		table.insert(errors, "event.window: must be shorter than event.every")
	end
	local perk = event.perk or {}
	perk.name = perk.name or "Gale-Head Aura"
	perk.boost, perk.lasts = perk.boost or 1, perk.lasts or 600
	event.perk = perk
	spec.event = event
end

-- The optional `hurricane` block (#888): MEGA HURRICANE every 5 to 10 minutes for 45 s, x5
-- Breeze, announced 15 s ahead. The calm between storms must outlast the warning.
local function checkHurricane(spec: any, errors: { string })
	if spec.template ~= "simulator" or spec.hurricane == nil then
		return
	end
	local h = spec.hurricane
	h.name, h.gap, h.warn, h.lasts =
		h.name or "MEGA HURRICANE", h.gap or { 300, 600 }, h.warn or 15, h.lasts or 45
	h.boost, h.lift, h.eggs, h.luck = h.boost or 4, h.lift or 120, h.eggs or 6, h.luck or 2
	if h.gap[1] > h.gap[2] or h.gap[1] <= h.warn then
		table.insert(errors, "hurricane.gap: [shortest, longest] calm, the shortest over `warn`")
	end
end

-- The optional `playtime` block (#888): gift slots open in rising order, and a pet gift names
-- an `exclusive` collectible (one no egg hatches), so the gift stays a gift.
-- A gift pays exactly one of these, each with all its fields and nothing else.
local GIFT_SHAPES =
	{ { "trains" }, { "amount", "currency" }, { "boost", "minutes" }, { "spin" }, { "pet" } }
local function giftShape(reward: any): boolean
	local keys = {}
	for key in reward do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, shape in GIFT_SHAPES do
		if table.concat(shape, ",") == table.concat(keys, ",") then
			return true
		end
	end
	return false
end
local function checkPlaytime(spec: any, errors: { string })
	local pets, last = {}, 0
	for _, item in (spec.collection or {}).collectibles or {} do
		pets[item.id] = item
	end
	for index, gift in (spec.playtime or {}).gifts or {} do
		if gift.at <= last then
			table.insert(errors, `playtime.gifts[{index}].at: must open after the slot before`)
		end
		last = gift.at
		local path = `playtime.gifts[{index}].reward`
		if not giftShape(gift.reward) then
			table.insert(
				errors,
				`{path}: one of trains, currency+amount, boost+minutes, spin or pet`
			)
		elseif
			gift.reward.currency and not table.find(spec.currencies or {}, gift.reward.currency)
		then
			table.insert(errors, `{path}.currency: {gift.reward.currency} is not a spec currency`)
		end
		local pet = gift.reward.pet and pets[gift.reward.pet]
		if gift.reward.pet and not (pet and pet.exclusive) then
			table.insert(errors, `playtime.gifts[{index}].reward.pet: not an exclusive collectible`)
		end
	end
	local streak = spec.streakGift and pets[spec.streakGift.pet]
	if spec.streakGift and not (streak and streak.exclusive) then
		table.insert(errors, "streakGift.pet: not an exclusive collectible")
	end
end

-- The optional `spawn` block (#888, simulator only): a 2x Breeze orb on the spawn pad (5
-- minutes, every 15) and a 2x Luck potion stand (5 minutes, free once, then a Gems refill).
-- Missing fields default; a refill must be in a spec currency.
-- The block with its defaults filled (also used by tests for a one-currency game).
function Spec.spawnDefaults(spawn: any, currencies: { string }): any
	local orb = spawn.orb or {}
	orb.name, orb.boost = orb.name or "2x Breeze Orb", orb.boost or "breeze"
	orb.seconds, orb.cooldown = orb.seconds or 300, orb.cooldown or 900
	local potion = spawn.potion or {}
	potion.name, potion.boost = potion.name or "2x Luck Potion", potion.boost or "luck"
	potion.seconds = potion.seconds or 300
	-- A refill defaults to the second currency (a game's premium one), else the only one.
	potion.refill = potion.refill or { currency = currencies[2] or currencies[1], amount = 5 }
	return { orb = orb, potion = potion }
end
local function checkSpawn(spec: any, errors: { string })
	if spec.template ~= "simulator" or spec.spawn == nil then
		return
	end
	spec.spawn = Spec.spawnDefaults(spec.spawn, spec.currencies or {})
	local refill = spec.spawn.potion.refill
	if not table.find(spec.currencies or {}, refill.currency) then
		table.insert(
			errors,
			`spawn.potion.refill.currency: {refill.currency} is not a spec currency`
		)
	end
end

-- Further events (#1017): each pays a known currency, and every publish.eventPlaceIds key names
-- one event's `place` with a whole place id (0 = not created yet: the portal shows, never hops).
local RESERVED = { dev = true, live = true, afk = true } -- the publish tool's own targets
local function checkEvents(spec: any, errors: { string })
	local places, critters = {}, {}
	for _, pet in (spec.collection or {}).collectibles or {} do
		critters[pet.id] = "collection"
	end
	for _, critter in ((spec.event or {}).egg or {}).critters or {} do
		critters[critter.id] = critters[critter.id] or "event"
	end
	for index, event in spec.events or {} do
		places[event.place] = true
		if not table.find(spec.currencies or {}, event.currency) then
			table.insert(errors, `events[{index}].currency: unknown currency {event.currency}`)
		end
		if RESERVED[event.place] then
			table.insert(errors, `events[{index}].place: {event.place} is a publish target`)
		end
		-- One inventory catalog holds every event's critters, so an id may appear only once.
		for _, critter in (event.egg or {}).critters or {} do
			if critters[critter.id] then
				table.insert(
					errors,
					`events[{index}].egg: {critter.id} is already in {critters[critter.id]}`
				)
			end
			critters[critter.id] = `events[{index}]`
		end
	end
	for key, id in (spec.publish or {}).eventPlaceIds or {} do
		if not places[key] then
			table.insert(errors, `publish.eventPlaceIds.{key}: no event has place {key}`)
		elseif type(id) ~= "number" or id < 0 or id % 1 ~= 0 then
			table.insert(
				errors,
				`publish.eventPlaceIds.{key}: needs a whole place id (0 = none yet)`
			)
		end
	end
end

-- The optional `streaming` block (#1569): per-game radii and model mode for the generated
-- place's Workspace. The schema types each field; here the window itself must be coherent.
local STREAM_MODES = {
	Default = true,
	Atomic = true,
	Persistent = true,
	PersistentPerPlayer = true,
	Nonatomic = true,
}
local STREAM_BEHAVIORS = { Default = true, Legacy = true, Improved = true }
local STREAM_INTEGRITY = { Default = true, Disabled = true, MinimumRadiusPause = true }
local function checkStreaming(spec: any, errors: { string })
	local s = spec.streaming
	if s == nil then
		return
	end
	if s.minRadius and s.targetRadius and s.minRadius > s.targetRadius then
		table.insert(errors, "streaming.minRadius: must not exceed streaming.targetRadius")
	end
	if s.mode and not STREAM_MODES[s.mode] then
		table.insert(errors, `streaming.mode: {s.mode} is not a ModelStreamingMode`)
	end
	if s.behavior and not STREAM_BEHAVIORS[s.behavior] then
		table.insert(errors, `streaming.behavior: {s.behavior} is not a ModelStreamingBehavior`)
	end
	if s.integrity and not STREAM_INTEGRITY[s.integrity] then
		table.insert(errors, `streaming.integrity: {s.integrity} is not a StreamingIntegrityMode`)
	end
end

-- The optional `minigames` block (#888, simulator only): a Storm Piñata the server clicks to
-- burst every 10 minutes (60-second window), and a Sky Obby chest every 10 minutes per player.
-- `pot`/`reward` count un-multiplied trains: the server's gain path applies every multiplier.
local function checkMinigames(spec: any, errors: { string })
	if spec.template ~= "simulator" then
		return
	end
	local games = spec.minigames or {}
	local pinata = games.pinata or {}
	pinata.every, pinata.window = pinata.every or 600, pinata.window or 60
	if pinata.window >= pinata.every then
		table.insert(errors, "minigames.pinata.window: must be shorter than pinata.every")
	end
	-- #1756: the burst spreads over 3x the area (World.ORB_FIELD), so 3x the orbs hold its
	-- density; the pot grows only 1.5x (3 trains an orb, was 6) for the longer sweep, not 3x.
	pinata.hits, pinata.orbs, pinata.pot = pinata.hits or 150, pinata.orbs or 30, pinata.pot or 90
	-- `players` is the server size `hits` is tuned for; the round's HP scales with who's
	-- online when the window opens (Rules.pinataHits), never below one player's share.
	pinata.players = pinata.players or 10
	games.pinata = pinata
	local obby = games.obby or {}
	obby.cooldown, obby.reward = obby.cooldown or 600, obby.reward or 120 -- 3x for the 3x climb (#1756 O3)
	games.obby = obby
	local gust = games.gust or {}
	-- Vast field (#1756, World.STAR_FIELD): 220 studs wide (was 110) takes a 36 studs/s starter
	-- glide 6.1 s to cross (was 3.1), so the window doubles to keep ~10 crossings (60*36/220).
	gust.every, gust.window = gust.every or 600, gust.window or 60
	if gust.window >= gust.every then
		table.insert(errors, "minigames.gust.window: must be shorter than gust.every")
	end
	-- 4x the stars hold the density, so a lone glider's catches scale with time (2x): half the
	-- pay per star (8, was 15) keeps their haul per window (~1x) and the pot (960, was 450) ~2x.
	gust.stars, gust.pay = gust.stars or 120, gust.pay or 8
	games.gust = gust
	local race = games.race or {}
	race.every, race.lobby = race.every or 900, race.lobby or 20
	if race.lobby >= race.every then
		table.insert(errors, "minigames.race.lobby: must be shorter than race.every")
	end
	race.course, race.lanes, race.speed = race.course or 1500, race.lanes or 3, race.speed or 40
	race.currency = race.currency or spec.currencies[2] or spec.currencies[1]
	if not table.find(spec.currencies or {}, race.currency) then
		table.insert(errors, `minigames.race.currency: {race.currency} is not a spec currency`)
	end
	race.prizes = race.prizes or { 25, 15, 10 }
	games.race = race
	spec.minigames = games
end

-- Badge and leaderboard ids name save keys and DataStores, so they must be unique.
local function checkCommon(spec: any, errors: { string })
	for _, field in { "badges", "leaderboards" } do
		local seen = {}
		for index, entry in spec[field] or {} do
			if seen[entry.id] then
				table.insert(errors, `{field}[{index}].id: duplicate {entry.id}`)
			end
			seen[entry.id] = true
		end
	end
	-- Generated pet models (#755): art.pets maps a collectible id to a Model asset id.
	local pets = spec.art and spec.art.pets
	if pets ~= nil and type(pets) ~= "table" then
		table.insert(errors, "art.pets: must be a map of pet id to Model asset id")
	end
	local known = {}
	for _, pet in (spec.collection or {}).collectibles or {} do
		known[pet.id] = true
	end
	for id, assetId in if type(pets) == "table" then pets else {} do
		if not known[id] then
			table.insert(errors, `art.pets.{id}: unknown collectible`)
		end
		if type(assetId) ~= "number" or assetId % 1 ~= 0 or assetId < 1000000 then
			table.insert(errors, `art.pets.{id}: must be a Model asset id >= 1000000`)
		end
	end
end

-- Checks the schema can't express, per template.
local CHECKS = {
	simulator = function(spec: any, errors: { string })
		for _, field in { "train", "rebirth", "egg" } do
			if not table.find(spec.currencies, spec[field].currency) then
				table.insert(errors, `{field}.currency: unknown currency {spec[field].currency}`)
			end
		end
		if spec.zones[1].cost ~= 0 then
			table.insert(errors, "zones[1].cost: the first zone must be free")
		end
		-- Title rungs (#888): the name stamps the overhead title; 100+ is generated.
		for index, rung in spec.rebirth.perks or {} do
			if rung.perk == "title" then
				if type(rung.name) ~= "string" or rung.name == "" then
					table.insert(errors, `rebirth.perks[{index}].name: a title rung needs a name`)
				end
				if rung.at >= 100 then
					table.insert(errors, `rebirth.perks[{index}].at: generated titles own 100+`)
				end
			end
		end
		local ok, collection = pcall(Collectibles.new, spec.collection)
		if not ok then
			table.insert(errors, `collection: {collection}`)
			return -- the egg checks below need well-formed pets
		end
		-- Per-zone eggs (#793): each collectible's `zone` sells an egg, and every egg hatches.
		-- `global` critters (#888) join every pool, so an egg still needs zone-native pets.
		local eggs = {}
		for _, egg in SimulatorRules.eggs(spec) do
			eggs[egg.id] = true
			local natives = 0
			for _, item in SimulatorRules.eggPool(spec, egg.id).collectibles do
				if not (item :: any).global then
					natives += 1
				end
			end
			if natives == 0 then
				table.insert(errors, `zones.{egg.id}.egg: no collectible has zone {egg.id}`)
			end
		end
		for index, item in spec.collection.collectibles or {} do
			if item.zone ~= nil and not eggs[item.zone] then
				local path = `collection.collectibles[{index}].zone`
				table.insert(errors, `{path}: {item.zone} is not a zone with an egg`)
			end
		end
		-- Index milestones (#888): exactly one of `at`/`pct` per rung; a `pct` rung must
		-- land at 1..#collectibles so it stays reachable for a human player.
		for index, m in spec.collection.milestones or {} do
			local path = `collection.milestones[{index}]`
			if (m.at ~= nil) == (m.pct ~= nil) then
				table.insert(errors, `{path}: needs exactly one of at or pct`)
			end
			if m.pct ~= nil then
				local at = math.ceil(#spec.collection.collectibles * m.pct / 100)
				if at < 1 or at > #spec.collection.collectibles then
					table.insert(errors, `{path}.pct: {m.pct}% lands at {at}, off the index`)
				end
			end
		end
		-- Daily challenges and weekly quests (#849): the checks the schema can't express.
		if spec.quests then
			for _, message in Quests.validate(spec.quests, spec.currencies) do
				table.insert(errors, `quests.{message}`)
			end
		end
		-- Sky Journey (#852 lane E): quest kinds earn points; rewards pay like quest rewards.
		if spec.journey then
			local function rewardOk(reward)
				return Quests.rewardOk(reward, spec.currencies)
			end
			for _, message in SkyJourney.validate(spec.journey, Quests.KINDS, rewardOk) do
				table.insert(errors, `journey.{message}`)
			end
		end
		-- Kite Workshop parts (#852 lane F): known rarities and every slot craftable.
		if spec.workshop then
			local rarities = {}
			for _, rarity in spec.collection.rarities do
				table.insert(rarities, rarity.name)
			end
			for _, message in Workshop.validate(spec.workshop, rarities) do
				table.insert(errors, `workshop.{message}`)
			end
		end
		-- Fuse machine + Enchant altar (#888): forms and enchants by id, shards a currency.
		for _, message in if spec.fuse then Fuse.validate(spec.fuse, spec) else {} do
			table.insert(errors, `fuse.{message}`)
		end
		for _, message in
			if spec.enchant then Enchant.validate(spec.enchant, spec.currencies) else {}
		do
			table.insert(errors, `enchant.{message}`)
		end
		-- Perk tree (#1179): a known currency and needs that point back up the tree.
		for _, message in
			if spec.perkTree then PerkTree.validate(spec.perkTree, spec.currencies) else {}
		do
			table.insert(errors, `perkTree.{message}`)
		end
		-- Sky Rings (#852 lane D): trails never overlap.
		for _, message in if spec.rings then SkyRings.validate(spec.rings) else {} do
			table.insert(errors, `rings.{message}`)
		end
		-- Tangle duels (#852 lane G): a full swing per duel, one duel per player at a time.
		for _, message in if spec.tangle then TangleDuel.validate(spec.tangle) else {} do
			table.insert(errors, `tangle.{message}`)
		end
		-- The Sky Atlas (#1756 E1): hand-tuned episodes keep the sawtooth and a known zone sky.
		for _, message in if spec.atlas then AtlasEpisodes.validate(spec.atlas, spec.zones) else {} do
			table.insert(errors, `atlas.{message}`)
		end
		-- Kite skydiving (#1167): a known zone, nested flare bands, ordered pay, time to land.
		if spec.dive then
			local zoneIds = {}
			for _, zone in spec.zones do
				table.insert(zoneIds, zone.id)
			end
			for _, message in DiveScore.validate(spec.dive, zoneIds) do
				table.insert(errors, `dive.{message}`)
			end
		end
		-- Redeem codes (#843): a reward pays a known currency amount or a known pet, once.
		local pets = collection.byId
		for index, entry in spec.codes or {} do
			local path, reward = `codes[{index}]`, entry.reward or {}
			local currency, pet = reward.currency ~= nil, reward.pet ~= nil
			if currency == pet then
				table.insert(errors, `{path}.reward: needs exactly one of currency or pet`)
			elseif currency and not table.find(spec.currencies, reward.currency) then
				table.insert(errors, `{path}.reward.currency: unknown {reward.currency}`)
			elseif currency and (type(reward.amount) ~= "number" or reward.amount <= 0) then
				table.insert(errors, `{path}.reward.amount: needs a positive number`)
			elseif pet and not pets[reward.pet] then
				table.insert(errors, `{path}.reward.pet: unknown collectible {reward.pet}`)
			end
		end
	end,
	collector = function(spec: any, errors: { string })
		for field, currency in { cash = spec.cash, ["rebirth.currency"] = spec.rebirth.currency } do
			if not table.find(spec.currencies, currency) then
				table.insert(errors, `{field}: unknown currency {currency}`)
			end
		end
		local ok, err = pcall(Collectibles.new, spec.collection)
		if not ok then
			table.insert(errors, `collection: {err}`)
		end
		local free = false
		for _, character in spec.collection.collectibles do
			free = free or character.value == 0
		end
		if not free then
			table.insert(
				errors,
				"collection.collectibles: needs a free (value 0) character to start"
			)
		end
	end,
	defense = function(spec: any, errors: { string })
		for _, field in { "summon", "levels", "rewards" } do
			if not table.find(spec.currencies, spec[field].currency) then
				table.insert(errors, `{field}.currency: unknown currency {spec[field].currency}`)
			end
		end
		local ok, err = pcall(Collectibles.new, spec.collection)
		if not ok then
			table.insert(errors, `collection: {err}`)
		end
		local pity = spec.summon.pity
		local rarityOk = not pity
		for _, rarity in spec.collection.rarities do
			rarityOk = rarityOk or rarity.name == pity.rarity
		end
		if not rarityOk then
			table.insert(errors, `summon.pity.rarity: unknown rarity {pity.rarity}`)
		end
		local starter = false
		for _, unit in spec.collection.collectibles do
			starter = starter or unit.id == spec.loadout.starter
			for _, stat in { "cost", "range", "damage", "fireRate" } do
				if type(unit[stat]) ~= "number" or unit[stat] <= 0 then
					table.insert(
						errors,
						`collection.collectibles: {unit.id}.{stat} must be a positive number`
					)
				end
			end
		end
		if not starter then
			table.insert(errors, `loadout.starter: unknown unit {spec.loadout.starter}`)
		end
		local normal = false
		for _, enemy in spec.enemies do
			normal = normal or not enemy.boss
		end
		if not normal then
			table.insert(errors, "enemies: needs at least one enemy that is not a boss")
		end
	end,
	obby = function(spec: any, errors: { string })
		for index, product in spec.monetization.products do
			if product.grant.action ~= "skipStage" then
				table.insert(
					errors,
					`monetization.products[{index}].grant.action: must be skipStage`
				)
			end
		end
		-- Trails are the climb's wow moments: the first lands early, each later one higher up.
		local seen, last = {}, 1
		for index, trail in spec.trails do
			local path = `trails[{index}]`
			if seen[trail.id] then
				table.insert(errors, `{path}.id: duplicate {trail.id}`)
			elseif trail.stage <= last or trail.stage > #spec.stages + 1 then
				table.insert(
					errors,
					`{path}.stage: must climb, up to the finish ({#spec.stages + 1})`
				)
			end
			seen[trail.id], last = true, trail.stage
		end
		if spec.trails[1].stage > 4 then
			table.insert(
				errors,
				"trails[1].stage: must be at most 4 so the first unlock lands early"
			)
		end
	end,
	tycoon = function(spec: any, errors: { string })
		for field, currency in { cash = spec.cash, ["rebirth.currency"] = spec.rebirth.currency } do
			if not table.find(spec.currencies, currency) then
				table.insert(errors, `{field}: unknown currency {currency}`)
			end
		end
		local first = spec.buttons[1]
		if first.cost ~= 0 or first.kind ~= "dropper" or first.requires then
			table.insert(errors, "buttons[1]: must be a free dropper with no requirement")
		end
		local seen = {}
		for index, button in spec.buttons do
			local path = `buttons[{index}]`
			if seen[button.id] then
				table.insert(errors, `{path}.id: duplicate {button.id}`)
			elseif button.requires and not seen[button.requires] then
				table.insert(errors, `{path}.requires: must name an earlier button`)
			elseif button.kind == "dropper" and not (button.value and button.interval) then
				table.insert(errors, `{path}: a dropper needs value and interval`)
			end
			seen[button.id] = true
		end
	end,
	rng = function(spec: any, errors: { string })
		local ok, err = pcall(Collectibles.new, spec.collection)
		if not ok then
			table.insert(errors, `collection: {err}`)
			return
		end
		local rank = nil
		for index, rarity in spec.collection.rarities do
			rank = if rarity.name == spec.pity.rarity then index else rank
		end
		if not rank or rank == 1 then
			table.insert(errors, "pity.rarity: must name a rarity rarer than the first")
		end
		for index, product in spec.monetization.products do
			local action = product.grant and product.grant.action
			if action ~= "potion" then
				table.insert(errors, `monetization.products[{index}]: unknown action {action}`)
			end
		end
		for index, pass in spec.monetization.passes do
			local luck = pass.perk and pass.perk.luck
			if luck ~= nil and not (type(luck) == "number" and luck >= 1) then
				table.insert(errors, `monetization.passes[{index}].perk.luck: must be >= 1`)
			end
		end
	end,
	rpg = function(spec: any, errors: { string })
		local function ids(list: { any }): { [string]: any }
			local found = {}
			for _, entry in list do
				found[entry.id] = entry
			end
			return found
		end
		local classes, enemies, zones = ids(spec.classes), ids(spec.enemies), ids(spec.zones)
		local function need(ok: any, message: string)
			if not ok then
				table.insert(errors, message)
			end
		end
		for _, class in spec.classes do
			local has = false
			for _, ability in spec.abilities do
				has = has or ability.class == class.id
			end
			need(has, `classes.{class.id}: needs an ability`)
		end
		for _, ability in spec.abilities do
			need(classes[ability.class], `abilities.{ability.id}: unknown class {ability.class}`)
		end
		for _, zone in spec.zones do
			for _, id in zone.enemies do
				need(enemies[id], `zones.{zone.id}: unknown enemy {id}`)
			end
		end
		local targets = { kill = enemies, collect = ids(spec.pickups), deliver = ids(spec.npcs) }
		for _, quest in spec.quests do
			local known = targets[quest.kind]
			need(
				known and known[quest.target],
				`quests.{quest.id}: unknown {quest.kind} target {quest.target}`
			)
		end
		local ok, err = pcall(Collectibles.new, spec.gear)
		need(ok, `gear: {err}`)
		for _, dungeon in spec.dungeons do
			need(zones[dungeon.zone], `dungeons.{dungeon.id}: unknown zone {dungeon.zone}`)
			need(enemies[dungeon.boss], `dungeons.{dungeon.id}: unknown boss {dungeon.boss}`)
			local chest, pool = false, nil
			if ok then
				chest, pool = pcall(RpgDungeon.chestSpec, spec, dungeon)
			end
			need(chest, `dungeons.{dungeon.id}: unknown chest rarity {dungeon.chest.rarity}`)
			local item = chest and ids(pool.collectibles)[dungeon.chest.guaranteed]
			need(not chest or item, `dungeons.{dungeon.id}: chest.guaranteed must be a chest item`)
		end
		for index, product in spec.monetization.products do
			local action = product.grant and product.grant.action
			need(
				action == "revive" or action == "key",
				`monetization.products[{index}]: unknown action {action}`
			)
		end
	end,
	grow = function(spec: any, errors: { string })
		if not table.find(spec.currencies, spec.coins) then
			table.insert(errors, `coins: unknown currency {spec.coins}`)
		end
		local seen = {}
		for index, seed in spec.seeds do
			if seen[seed.id] then
				table.insert(errors, `seeds[{index}].id: duplicate {seed.id}`)
			end
			seen[seed.id] = true
		end
		if spec.weather.lasts >= spec.weather.every then
			table.insert(errors, "weather.lasts: must be shorter than weather.every")
		end
		-- Every mutation must stay reachable at the strongest weather boost.
		local boost, total = 1, 0
		for _, event in spec.weather.events do
			boost = math.max(boost, event.boost)
		end
		for _, mutation in spec.mutations do
			total += mutation.chance * boost
		end
		if total > 1 then
			table.insert(errors, "mutations: chances times the top weather boost add up past 100%")
		end
		for index, product in spec.monetization.products do
			local action = product.grant and product.grant.action
			if action ~= nil and action ~= "restock" then
				table.insert(errors, `monetization.products[{index}]: unknown action {action}`)
			end
		end
	end,
	tame = function(spec: any, errors: { string })
		local ok, err = pcall(Collectibles.new, spec.collection)
		if not ok then
			table.insert(errors, `collection: {err}`)
			return
		end
		local zones = {}
		for index, zone in spec.zones do
			zones[zone.id] = index
		end
		local homes = {}
		for index, creature in spec.collection.collectibles do
			if not zones[creature.zone] then
				local path = `collection.collectibles[{index}].zone`
				table.insert(errors, `{path}: unknown zone {creature.zone}`)
			end
			homes[creature.zone] = true
		end
		for index, zone in spec.zones do
			if not homes[zone.id] then
				table.insert(errors, `zones[{index}]: no creature lives in {zone.id}`)
			end
		end
		if spec.zones[1].bond ~= 0 then
			table.insert(errors, "zones[1].bond: the first zone must be open")
		end
		for _, rarity in spec.collection.rarities do
			local window = spec.taming.windows[rarity.name]
			if type(window) ~= "number" or window <= 0 or window > 1 then
				table.insert(errors, `taming.windows.{rarity.name}: must be in (0, 1]`)
			end
		end
		for index, product in spec.monetization.products do
			if product.grant.action ~= "lure" then
				table.insert(errors, `monetization.products[{index}].grant.action: must be lure`)
			end
		end
	end,
	fighter = function(spec: any, errors: { string })
		if not table.find(spec.currencies, spec.coins) then
			table.insert(errors, `coins: unknown currency {spec.coins}`)
		end
		for _, list in { "techniques", "raids" } do
			local seen = {}
			for index, entry in spec[list] do
				if seen[entry.id] then
					table.insert(errors, `{list}[{index}].id: duplicate {entry.id}`)
				end
				seen[entry.id] = true
			end
		end
		for index, technique in spec.techniques do
			if not table.find(spec.stats, technique.stat) then
				table.insert(errors, `techniques[{index}].stat: unknown stat {technique.stat}`)
			end
		end
		if spec.ranks[1].total ~= 0 then
			table.insert(errors, "ranks[1].total: the first rank must start at 0")
		end
		for index = 2, #spec.ranks do
			if spec.ranks[index].total <= spec.ranks[index - 1].total then
				table.insert(errors, `ranks[{index}].total: must be above the rank before`)
			end
		end
		local form = spec.transformation
		if form.tiers then
			-- Avatar tiers (#208 part 8); a milestone is a rank or raid boss id reached.
			local config = { charge = form.charge or 1, tiers = form.tiers }
			for _, problem in Transform.check(config) do
				table.insert(errors, `transformation.{problem}`)
			end
			for index, tier in form.tiers do
				local milestone = tier.unlock.milestone
				local known = false
				for _, list in { spec.ranks, spec.raids } do
					for _, entry in list do
						known = known or entry.id == milestone
					end
				end
				if not AvatarFx.SHAPES[tier.aura] then
					table.insert(
						errors,
						`transformation.tiers[{index}].aura: unknown shape {tier.aura}`
					)
				end
				if milestone and not known then
					table.insert(
						errors,
						`transformation.tiers[{index}].unlock.milestone: unknown rank or raid {milestone}`
					)
				end
			end
		elseif not (form.total and form.multiplier and form.seconds and form.cooldown) then
			table.insert(
				errors,
				"transformation: needs tiers, or total, multiplier, seconds and cooldown"
			)
		end
		for index, product in spec.monetization.products do
			if product.grant.action ~= "transform" then
				table.insert(
					errors,
					`monetization.products[{index}].grant.action: must be transform`
				)
			end
		end
	end,
	raise = function(spec: any, errors: { string })
		if not table.find(spec.currencies, spec.coins) then
			table.insert(errors, `coins: unknown currency {spec.coins}`)
		end
		for _, list in { "items", "evolutions.branches" } do
			local seen = {}
			for index, entry in if list == "items" then spec.items else spec.evolutions.branches do
				if seen[entry.id] then
					table.insert(errors, `{list}[{index}].id: duplicate {entry.id}`)
				end
				seen[entry.id] = true
			end
		end
		if spec.stages[1].growth ~= 0 then
			table.insert(errors, "stages[1].growth: the first stage must start at 0")
		end
		for index = 2, #spec.stages do
			if spec.stages[index].growth <= spec.stages[index - 1].growth then
				table.insert(errors, `stages[{index}].growth: must be above the stage before`)
			end
		end
		if spec.evolutions.growth <= spec.stages[#spec.stages].growth then
			table.insert(errors, "evolutions.growth: must be above the last stage")
		end
		if spec.care.offline.floor >= spec.care.max or spec.growth.threshold > spec.care.max then
			table.insert(errors, "care: offline.floor and growth.threshold must fit under care.max")
		end
		for index, product in spec.monetization.products do
			if product.grant.action ~= "stageUp" then
				table.insert(errors, `monetization.products[{index}].grant.action: must be stageUp`)
			end
		end
	end,
}

function Spec.parse(text: string, template: string): (any, { string })
	local ok, spec = pcall(serde.decode, "yaml", text)
	if not ok then
		return nil, { `(root): invalid YAML: {spec}` }
	end
	local schema = CHECKS[template] and schemaFor(template)
	if not schema then
		return nil, { `template: unknown template {template}` }
	end
	-- Every template accepts hand-written translation overrides; Localization checks them.
	local translations = type(spec) == "table" and spec.translations
	if translations then
		spec.translations = nil
	end
	-- Social loops are opt-in for every template: check the block on its own schema.
	local social = if type(spec) == "table" then spec.social else nil
	if social ~= nil then
		spec.social = nil
	end
	local errors = Schema.validate(schema, spec)
	if social ~= nil then
		spec.social = social
		for _, message in Schema.validate(SOCIAL, social) do
			local path = string.gsub(message, "^%(root%)", "", 1)
			table.insert(errors, if path == message then `social.{message}` else `social{path}`)
		end
		for _, key in { "invites", "groupReward" } do
			local block = type(social) == "table" and social[key]
			if #errors == 0 and block and not table.find(spec.currencies or {}, block.currency) then
				table.insert(errors, `social.{key}.currency: unknown currency {block.currency}`)
			end
		end
	end
	if #errors > 0 then
		return nil, errors
	end
	spec.translations = translations or nil
	CHECKS[template](spec, errors)
	-- Fills default names before the translation check, so an override for one is accepted.
	checkSpawn(spec, errors)
	checkHurricane(spec, errors)
	if type(translations) ~= "table" and translations ~= nil then
		table.insert(errors, "translations: must be a map of source text to locales")
	else
		for _, message in select(2, Localization.csv(spec)) do
			table.insert(errors, message)
		end
	end
	checkCommon(spec, errors)
	checkLiveOps(spec, errors)
	checkEvent(spec, errors)
	checkEvents(spec, errors)
	checkMinigames(spec, errors)
	checkStreaming(spec, errors)
	checkPlaytime(spec, errors)
	local okCatalogue, catalogueError =
		pcall(Catalogue.new, spec.monetization, spec.currencies or {})
	if not okCatalogue then
		table.insert(errors, `monetization: {catalogueError}`)
	end
	for _, message in Ladder.errors(spec.monetization) do
		table.insert(errors, message)
	end
	return if #errors == 0 then spec else nil, errors
end

return Spec
