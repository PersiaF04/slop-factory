-- Sample game spec for the rpg template ("Emberwild Saga", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.

return {
	template = "rpg",
	name = "Emberwild Saga",
	slug = "emberwild-saga",
	uniqueMechanic = "A party shares one growing XP pool: every extra member adds a quarter more XP per kill",
	saveVersion = 3,
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	theme = { primary = "#c2410c", accent = "#facc15" },
	-- XP from level L to L+1 is floor(base * L ^ exponent); no XP past maxLevel.
	xp = { base = 50, exponent = 1.5, maxLevel = 30 },
	statPointsPerLevel = 3,
	-- Rested XP: each offline hour banks perHour of a level's XP, up to cap levels; kills
	-- pay double until it is spent.
	rested = { perHour = 0.25, cap = 1.5 },
	-- Starting classes: style picks the attack stat (melee/ranged: strength, magic: mana).
	-- stats = { strength, defence, speed, mana } at level 1.
	classes = {
		{ id = "warden", name = "Warden", style = "melee", stats = { 5, 4, 2, 1 } },
		{ id = "ranger", name = "Ranger", style = "ranged", stats = { 4, 2, 5, 1 } },
		{ id = "mystic", name = "Mystic", style = "magic", stats = { 1, 2, 3, 6 } },
	},
	-- What each stat point is worth.
	scaling = {
		health = { base = 100, perLevel = 10, perDefence = 8 },
		power = 0.05, -- +5% ability damage per attack-stat point
		armour = 40, -- damage taken is cut by defence / (defence + armour)
		walkSpeed = { base = 16, perSpeed = 0.25, max = 26 },
		mana = { base = 20, perMana = 6, regen = 3 }, -- regen: mana per second
	},
	-- One ability per button; cooldown in seconds, mana spent per use, range in studs.
	abilities = {
		{
			id = "cleave",
			name = "Cleave",
			class = "warden",
			power = 18,
			cooldown = 1,
			mana = 0,
			range = 8,
		},
		{
			id = "volley",
			name = "Volley",
			class = "ranger",
			power = 14,
			cooldown = 1,
			mana = 0,
			range = 40,
		},
		{
			id = "ember_bolt",
			name = "Ember Bolt",
			class = "mystic",
			power = 22,
			cooldown = 2,
			mana = 8,
			range = 36,
		},
	},
	enemyReach = 6, -- studs: enemies hit players this close, once a second
	enemies = {
		{ id = "ash_sprite", name = "Ash Sprite", health = 40, damage = 6, xp = 12, drop = 0.2 },
		{
			id = "cinder_boar",
			name = "Cinder Boar",
			health = 90,
			damage = 11,
			xp = 30,
			drop = 0.35,
		},
		{ id = "ash_tyrant", name = "Ash Tyrant", health = 900, damage = 24, xp = 400, drop = 1 }, -- boss
	},
	-- Zones open at a character level; `spawns` enemies stand in a ring round `origin`.
	zones = {
		{
			id = "cinder_glade",
			name = "Cinder Glade",
			level = 1,
			enemies = { "ash_sprite", "cinder_boar" },
			origin = { 0, 3, 60 },
			spawns = 6,
		},
	},
	-- Gear drops from enemies (chance per kill = enemy.drop), one equipped per slot.
	-- stats = { strength, defence, speed, mana } added while equipped.
	gear = {
		capacity = 24,
		pity = 8, -- the 8th kill in a row without a drop always drops
		rarities = {
			{ name = "Common", weight = 70 },
			{ name = "Rare", weight = 25 },
			{ name = "Epic", weight = 5 },
		},
		collectibles = {
			{
				id = "ash_blade",
				name = "Ash Blade",
				rarity = "Common",
				value = 5,
				slot = "weapon",
				stats = { 2, 0, 0, 0 },
			},
			{
				id = "bark_mail",
				name = "Bark Mail",
				rarity = "Common",
				value = 5,
				slot = "armour",
				stats = { 0, 2, 0, 0 },
			},
			{
				id = "ember_staff",
				name = "Ember Staff",
				rarity = "Rare",
				value = 20,
				slot = "weapon",
				stats = { 0, 0, 0, 4 },
			},
			{
				id = "wind_charm",
				name = "Wind Charm",
				rarity = "Rare",
				value = 20,
				slot = "charm",
				stats = { 0, 0, 3, 0 },
			},
			{
				id = "sunforged_plate",
				name = "Sunforged Plate",
				rarity = "Epic",
				value = 80,
				slot = "armour",
				stats = { 1, 6, 0, 0 },
			},
		},
	},
	-- Where players take and turn in quests, the pickups collect quests count and the NPCs
	-- deliver quests visit, each at a world position.
	board = { name = "Quest Board", origin = { 0, 3, 20 } },
	pickups = { { id = "ember_shard", name = "Ember Shard", origin = { 30, 2, 70 } } },
	npcs = { { id = "glade_keeper", name = "Glade Keeper", origin = { -30, 3, 40 } } },
	-- Quests from NPC boards. kind: kill (enemy id), collect (pickup id), deliver (NPC id).
	-- Each is done once (a `repeatable` bounty can be taken again); turning it in grants its xp.
	quests = {
		{
			id = "ash_cull",
			name = "Ash Cull",
			kind = "kill",
			target = "ash_sprite",
			count = 5,
			xp = 60,
			level = 1,
		},
		{
			id = "ember_shards",
			name = "Ember Shards",
			kind = "collect",
			target = "ember_shard",
			count = 3,
			xp = 80,
			level = 2,
		},
		{
			id = "boar_bounty", -- repeatable: a short goal at every level once the story quests are done
			name = "Boar Bounty",
			kind = "kill",
			target = "cinder_boar",
			count = 3,
			xp = 90,
			level = 3,
			repeatable = true,
		},
		{
			id = "warm_letter",
			name = "A Warm Letter",
			kind = "deliver",
			target = "glade_keeper",
			count = 1,
			xp = 40,
			level = 1,
		},
	},
	-- Parties of up to `size`; a kill's xp is shared by members in `range` studs, with a
	-- `bonus` per extra member so grouping up never pays less than playing alone.
	party = { size = 4, bonus = 0.25, range = 120 },
	-- A dungeon per zone: a boss, then a chest of `chest.rolls` gear at `chest.rarity` or
	-- better. One free run per `cooldown` seconds; a Dungeon Key skips the wait. A key run is
	-- a paid random item (#93): restricted players get `chest.guaranteed` instead of rolls.
	-- Players enter at `origin` and fight the boss in the `arena`.
	dungeons = {
		{
			id = "hollow_keep",
			name = "Hollow Keep",
			zone = "cinder_glade",
			level = 3,
			boss = "ash_tyrant",
			cooldown = 600,
			chest = { rolls = 2, rarity = "Rare", guaranteed = "wind_charm" },
			origin = { 40, 3, 20 },
			arena = { 0, 3, 400 },
		},
	},
	-- Product and pass ids are placeholders until the game's products exist on Roblox.
	monetization = {
		products = {
			{ id = 61, name = "Revive", grant = { action = "revive" } },
			{ id = 62, name = "Dungeon Key", grant = { action = "key" } },
		},
		passes = {
			{ id = 63, name = "Big Backpack", perk = { capacity = 24 } },
			{ id = 64, name = "Double XP", perk = { xp = 2 } },
		},
	},
	-- Spec badges award on marked moments (#327); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstLeviathan",
			name = "Rust Buster",
			description = "Sink the Rust Leviathan in the Sunken Foundry",
			badgeId = 5,
			on = "boss-kill",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topLevel", stat = "level" },
	},
	-- Live ops (#337): streak options come from `Hooks.liveops`; events are the
	-- LiveConfig entry (`lune run tools/liveops`).
	liveops = { events = {} },
}
