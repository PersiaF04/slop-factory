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
}
