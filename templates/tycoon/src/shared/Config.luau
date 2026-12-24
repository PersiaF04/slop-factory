-- Sample game spec for the tycoon template ("Ore Works", an original theme).
-- The factory CLI (#8) will generate this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	name = "Ore Works",
	saveVersion = 1,
	currencies = { "Cash", "Gems" },
	currency = "Cash", -- what buttons cost and what collecting pays
	oreValue = 1, -- cash per ore before conveyor and multiplier bonuses
	plots = { count = 6, spacing = 80 },
	offlineCapSeconds = 7200,
	rebirth = {
		currency = "Cash",
		baseCost = 50000,
		growth = 2,
		bonusPerRebirth = 0.5,
		reset = { "Cash" },
	},
	-- Buy in order. The first two are free so income starts with no spend.
	buttons = {
		{ id = "drill", name = "Ore Drill", cost = 0, kind = "dropper", rate = 1 },
		{
			id = "bin",
			name = "Ore Bin",
			cost = 0,
			kind = "collector",
			requires = "drill",
			capacity = 60,
		},
		{ id = "belt", name = "Belt", cost = 100, kind = "conveyor", requires = "bin", mult = 2 },
	},
	monetization = {
		products = { { id = 1, name = "Gem Pack", grant = { currency = "Gems", amount = 100 } } },
		passes = {
			{ id = 2, name = "Double Cash", perk = { bonus = 1 } },
			{ id = 3, name = "Auto Collect", perk = { autoCollect = true } },
		},
	},
}
