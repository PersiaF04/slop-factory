-- Sample game spec for the tower defence template ("Mossgate Defence", an original theme with
-- units and enemies made for this project). The factory CLI generates this from a spec.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	name = "Mossgate Defence",
	saveVersion = 1,
	currencies = { "Coins", "Gems" },
	match = { cash = 250, lives = 20, players = 4, waves = 10 },
	-- Wave n has count + (n - 1) * countGrowth enemies; health and speed grow per wave.
	waves = { count = 6, countGrowth = 2, health = 1.18, speed = 1.03, bossEvery = 5, spacing = 1 },
	difficulties = {
		{ id = "easy", name = "Easy", health = 0.75, lives = 30, reward = 0.8 },
		{ id = "normal", name = "Normal", health = 1, lives = 20, reward = 1 },
		{ id = "hard", name = "Hard", health = 1.5, lives = 10, reward = 1.5 },
	},
	enemies = {
		{ id = "slug", name = "Grumble Slug", health = 20, speed = 4, reward = 6 },
		{ id = "beetle", name = "Rust Beetle", health = 45, speed = 3, reward = 10 },
		{
			id = "toad",
			name = "Thunder Toad",
			health = 600,
			speed = 1.5,
			reward = 120,
			boss = true,
		},
	},
	map = {
		path = { { 0, 0 }, { 60, 0 }, { 60, 40 }, { 120, 40 } },
		spots = { { 30, 10 }, { 50, 20 }, { 70, 20 }, { 90, 30 }, { 100, 50 }, { 30, -10 } },
	},
}
