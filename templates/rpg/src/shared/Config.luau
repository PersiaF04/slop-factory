-- Sample game spec for the rpg template ("Emberwild Saga", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.

return {
	template = "rpg",
	name = "Emberwild Saga",
	slug = "emberwild-saga",
	saveVersion = 1,
	theme = { primary = "#c2410c", accent = "#facc15" },
	-- XP from level L to L+1 is floor(base * L ^ exponent); no XP past maxLevel.
	xp = { base = 50, exponent = 1.5, maxLevel = 30 },
	statPointsPerLevel = 3,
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
		mana = { base = 20, perMana = 6 },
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
	enemies = {
		{ id = "ash_sprite", name = "Ash Sprite", health = 40, damage = 6, xp = 12 },
		{ id = "cinder_boar", name = "Cinder Boar", health = 90, damage = 11, xp = 30 },
	},
	-- Zones open at a character level.
	zones = {
		{
			id = "cinder_glade",
			name = "Cinder Glade",
			level = 1,
			enemies = { "ash_sprite", "cinder_boar" },
		},
	},
}
