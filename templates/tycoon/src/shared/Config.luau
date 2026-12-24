-- Sample game spec for the tycoon template ("Ore Works", an original theme).
-- The factory CLI (#8) will generate this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.
-- The first two buttons are free (a dropper, then a collector), so income starts with no spend.

return {
	name = "Ore Works",
	saveVersion = 1,
	currencies = { "Cash", "Gems" },
	plots = { count = 6, spacing = 80 },
	tick = 1,
	offlineCapSeconds = 7200,
	rebirth = {
		currency = "Cash",
		baseCost = 50000,
		growth = 2,
		bonusPerRebirth = 0.5,
		reset = { "Cash" },
	},
	buttons = {
		{ id = "dropper_1", name = "Pebble Dropper", cost = 0, kind = "dropper", rate = 1 },
		{
			id = "collector_1",
			name = "Hopper",
			cost = 0,
			kind = "collector",
			requires = "dropper_1",
			capacity = 50,
		},
		{
			id = "conveyor_1",
			name = "Belt",
			cost = 25,
			kind = "conveyor",
			requires = "collector_1",
			mult = 1.5,
		},
		{
			id = "dropper_2",
			name = "Iron Dropper",
			cost = 150,
			kind = "dropper",
			requires = "conveyor_1",
			rate = 4,
		},
	},
	monetization = {
		products = { { id = 1, name = "Gem Pack", grant = { currency = "Gems", amount = 100 } } },
		passes = {
			{ id = 2, name = "Double Cash", perk = { bonus = 1 } },
			{ id = 3, name = "Auto Collect", perk = { autoCollect = true } },
		},
	},
}
