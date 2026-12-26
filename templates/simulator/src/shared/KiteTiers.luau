-- The kite tier road (#852): each tier unlocks at a Bigger Kite level (the Upgrade
-- attribute). Shared by the flying visuals (games/<slug>/client/PlayerKites.client.luau)
-- and the HUD's Kite Road card, so the road shows exactly what a player flies.
local KiteTiers = {}

-- Each tier: the level it starts at, its name, what it does, its size, and how to build it.
-- Abilities stack: a later kite keeps every earlier one.
KiteTiers.list = {
	{ at = 0, name = "Paper Diamond", perk = "Your first kite", size = 1, mesh = "PaperDiamond" },
	{ at = 5, name = "Box Kite", perk = "Run faster", size = 1.4, speed = 1.25, mesh = "BoxKite" },
	{
		at = 10,
		name = "Sky Dragon",
		perk = "Double jump",
		size = 1.8,
		jumps = 2,
		mesh = "SkyDragon",
	},
	{
		at = 15,
		name = "Giant Rubber Duck",
		perk = "Hold jump to glide",
		size = 2.4,
		glide = true,
		mesh = "GiantRubberDuck",
	},
	{
		at = 20,
		name = "Flying Whale",
		perk = "Super jump",
		size = 3.2,
		jump = 1.6,
		mesh = "FlyingWhale",
	},
	{ at = 25, name = "Hot Dog Zeppelin", perk = "Even faster", size = 4, speed = 1.4 },
	{
		at = 30,
		name = "Toaster of Destiny",
		perk = "Triple jump",
		size = 4.4,
		speed = 1.5,
		jumps = 3,
		mesh = "ToasterOfDestiny",
	},
	{ at = 35, name = "Spin-Cycle Washer", perk = "Mega jump", size = 4.8, jump = 2 },
	{
		at = 40,
		name = "Shark in Sunglasses",
		perk = "Zoom",
		size = 5.4,
		speed = 1.75,
		mesh = "SharkInSunglasses",
	},
	{
		at = 45,
		name = "Croissant Crocodile",
		perk = "Buttery speed",
		size = 6,
		speed = 1.9,
		sound = "croissantCrunch",
		mesh = "CroissantCrocodile",
	},
	{
		at = 50,
		name = "The Actual Moon",
		perk = "Low gravity, five jumps",
		size = 8,
		jumps = 5,
		jump = 2.3,
		sound = "moonChoir",
		mesh = "TheActualMoon",
	},
	{
		at = 55,
		name = "Pickle King",
		perk = "Six jumps",
		size = 6.5,
		jumps = 6,
		sound = "pickleCrunch",
		mesh = "PickleKing",
	},
	{
		at = 65,
		name = "Disco Octopus",
		perk = "Ultra jump",
		size = 7,
		jump = 2.7,
		sound = "discoWobble",
		mesh = "DiscoOctopus",
	},
	{
		at = 75,
		name = "Goose in a Taco",
		perk = "Honk speed",
		size = 7.5,
		speed = 2.1,
		sound = "gooseHonk",
		mesh = "GooseInATaco",
	},
	{
		at = 90,
		name = "Grandma's Sofa Rocket",
		perk = "Seven jumps, top speed",
		size = 9,
		speed = 2.3,
		jumps = 7,
		jump = 2.8,
		sound = "sofaRocket",
		mesh = "GrandmasSofaRocket",
	},
}

function KiteTiers.tierFor(level: number): (any, number)
	local tier, index = KiteTiers.list[1], 1
	for i, t in KiteTiers.list do
		if level >= t.at then
			tier, index = t, i
		end
	end
	return tier, index
end

-- The abilities a tier gives, with every earlier tier's folded in.
function KiteTiers.perksFor(index: number): { [string]: any }
	local p = { speed = 1, jumps = 1, glide = false, jump = 1 }
	for i = 1, index do
		local t = KiteTiers.list[i]
		p.speed = math.max(p.speed, t.speed or 1)
		p.jumps = math.max(p.jumps, t.jumps or 1)
		p.jump = math.max(p.jump, t.jump or 1)
		p.glide = p.glide or t.glide == true
	end
	return p
end

return KiteTiers
