-- Sample game spec for the tycoon template ("Moss Mill", an original theme).
-- The factory CLI generates this file from games/<slug>/spec.yaml.
-- Product and pass ids are placeholders until the game's products exist on Roblox.

return {
	template = "tycoon",
	style = "classic", -- or "anime" (#208): fonts and outlines from the style pack
	audience = "all-ages",
	name = "Moss Mill",
	uniqueMechanic = "Build a moss mill one press at a time, each button unlocking the next machine",
	slug = "moss-mill",
	saveVersion = 2,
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
			cost = 15, -- the first paid build within 30 s at the starter's pace (#686)
			kind = "conveyor",
			requires = "dropper1",
		},
		{
			id = "dropper2",
			name = "Moss Press",
			cost = 100,
			kind = "dropper",
			value = 5,
			interval = 2,
			requires = "conveyor",
		},
		{ id = "walls", name = "Bark Walls", cost = 300, kind = "wall", requires = "dropper2" },
		{
			id = "dropper3",
			name = "Fern Funnel",
			cost = 400,
			kind = "dropper",
			value = 14,
			interval = 2,
			requires = "walls",
		},
		{
			id = "dropper4",
			name = "Lichen Kiln",
			cost = 1200,
			kind = "dropper",
			value = 40,
			interval = 4,
			requires = "dropper3",
		},
		{
			id = "dropper5",
			name = "Glow Vat",
			cost = 2400,
			kind = "dropper",
			value = 60,
			interval = 3,
			requires = "dropper4",
		},
		{
			id = "dropper6",
			name = "Spore Tower",
			cost = 4800,
			kind = "dropper",
			value = 120,
			interval = 3,
			requires = "dropper5",
		},
	},
	-- Greedy play reaches the first rebirth in about 13 minutes with no wait over 2.
	rebirth = {
		currency = "Cash",
		baseCost = 9000,
		growth = 1.11,
		bonusPerRebirth = 0.1, -- compounds: x1.1 Cash a rebirth
		reset = { "Cash" },
	},
	idle = { maxOfflineSeconds = 7200, rate = 0.5 },
	-- Co-play: +10% Cash for each friend on the server, up to four; an invite pays both 100 Cash.
	social = {
		friendBonus = { perFriend = 0.1, maxFriends = 4 },
		invites = {
			currency = "Cash",
			inviteeReward = 100,
			inviterReward = 100,
			maxInviterRewards = 20,
		},
	},
	-- Reasons to come back: a daily streak (Cash for streak day k, then the list repeats) and a
	-- weekend boost (+1 = double Cash, Saturday and Sunday UTC).
	returns = { daily = { 100, 200, 400, 800, 1500, 2500, 5000 }, weekend = 1 },
	-- Framework LiveOps (#335) pays the streak on a ClaimStreak tap; LiveConfig events come
	-- from `lune run tools/liveops`.
	liveops = {
		streak = {
			currency = "Cash",
			rewards = { 100, 200, 400, 800, 1500, 2500, 5000 },
			resetHour = 0,
		},
		events = {},
	},
	monetization = {
		products = {
			{ id = 21, name = "Cash Crate", grant = { currency = "Cash", amount = 1000 } },
		},
		passes = {
			{ id = 22, name = "Double Cash", perk = { bonus = 1 } },
			{ id = 23, name = "Auto Collect", perk = { autoCollect = true } },
		},
	},
	-- Spec badges award on marked moments (#324); badgeId is a publish-time placeholder.
	badges = {
		{
			id = "firstKiln",
			name = "Kiln Starter",
			description = "Reach your first build milestone",
			badgeId = 24,
			on = "milestone",
		},
	},
	-- Board ids map to OrderedDataStores; `stat` names a leaderstat or save field.
	leaderboards = {
		{ id = "topRebirths", stat = "rebirths" },
	},
}
