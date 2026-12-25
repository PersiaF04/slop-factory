-- Sample game spec for the tycoon template ("Moss Mill", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "tycoon",
	name = "Moss Mill",
	uniqueMechanic = "Build a moss mill one press at a time, each button unlocking the next machine",
	slug = "moss-mill",
	saveVersion = 1,
	theme = { primary = "#2f9e44", accent = "#fab005" },
	currencies = { "Cash" },
	cash = "Cash",
	plots = 6,
	-- Build order: a button shows once the one it `requires` is built. Droppers pay `value`
	-- into the plot's collector every `interval` seconds; other kinds are scenery.
	buttons = {
		{
			id = "dropper1",
			name = "Spore Dropper",
			cost = 0,
			kind = "dropper",
			value = 1,
			interval = 1,
		},
		{
			id = "conveyor",
			name = "Root Belt",
			cost = 50,
			kind = "conveyor",
			requires = "dropper1",
		},
		{
			id = "dropper2",
			name = "Moss Press",
			cost = 200,
			kind = "dropper",
			value = 5,
			interval = 2,
			requires = "conveyor",
		},
		{ id = "walls", name = "Bark Walls", cost = 500, kind = "wall", requires = "dropper2" },
		{
			id = "dropper3",
			name = "Lichen Kiln",
			cost = 2500,
			kind = "dropper",
			value = 40,
			interval = 4,
			requires = "walls",
		},
	},
	rebirth = {
		currency = "Cash",
		baseCost = 10000,
		growth = 2,
		bonusPerRebirth = 0.25,
		reset = { "Cash" },
	},
	idle = { maxOfflineSeconds = 7200, rate = 0.5 },
	monetization = {
		products = {
			{ id = 21, name = "Cash Crate", grant = { currency = "Cash", amount = 1000 } },
		},
		passes = {
			{ id = 22, name = "Double Cash", perk = { bonus = 1 } },
			{ id = 23, name = "Auto Collect", perk = { autoCollect = true } },
		},
	},
}
