-- KiteTiers (#852): every kite tier of Kite Rush — the level it starts at, its name, its
-- headline perk and how to build or preview it — shared by PlayerKites (abilities and the
-- flown models) and the HUD's Kite Road card. Abilities stack: a later kite keeps every
-- earlier one.
local KiteTiers = {}

KiteTiers.TIERS = {
	{
		at = 0,
		name = "Paper Diamond",
		perk = "Hold jump in the air to glide",
		size = 1,
		mesh = "PaperDiamond",
	},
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
		perk = "Long glide",
		size = 2.4,
		glide = 1.3,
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
	{
		at = 25,
		name = "Hot Dog Zeppelin",
		perk = "Even faster",
		size = 4,
		speed = 1.4,
		mesh = "HotDogZeppelin",
	},
	{
		at = 30,
		name = "Toaster of Destiny",
		perk = "Triple jump",
		size = 4.4,
		speed = 1.5,
		jumps = 3,
		mesh = "ToasterOfDestiny",
	},
	{
		at = 35,
		name = "Spin-Cycle Washer",
		perk = "Mega jump",
		size = 4.8,
		jump = 2,
		mesh = "SpinCycleWasher",
	},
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

-- Card text (the HardcodedUi gate wants player-facing strings in a table, #156).
KiteTiers.TEXT = {
	title = "Kite Road",
	level = "Lv %d",
	next = "next",
	first = "Your starter kite",
	missing = "Kite coming soon",
	icon = "🪁", -- a tier with no mesh previews as this glyph
}

function KiteTiers.tierFor(level: number): (any, number)
	local tier, index = KiteTiers.TIERS[1], 1
	for i, t in KiteTiers.TIERS do
		if level >= t.at then
			tier, index = t, i
		end
	end
	return tier, index
end

-- The abilities a tier gives, with every earlier tier's folded in.
function KiteTiers.perksFor(index: number): any
	local p = { speed = 1, jumps = 1, glide = 1, jump = 1 }
	for i = 1, index do
		local t = KiteTiers.TIERS[i]
		p.speed = math.max(p.speed, t.speed or 1)
		p.jumps = math.max(p.jumps, t.jumps or 1)
		p.jump = math.max(p.jump, t.jump or 1)
		p.glide = math.max(p.glide, t.glide or 1)
	end
	return p
end

-- Every kite glides (#968): hold jump in the air to float down and fly where you steer.
-- Bigger kites fly faster and sink slower, and a glide perk multiplies both, so buying
-- kites changes how far you can travel. Studs per second: forward speed and fall cap.
function KiteTiers.glideFor(index: number): { speed: number, sink: number }
	local perks, size = KiteTiers.perksFor(index), 0
	for i = 1, index do -- the biggest kite so far: a smaller later kite never glides worse
		size = math.max(size, KiteTiers.TIERS[i].size)
	end
	local speed = (30 + size * 6) * perks.glide
	local sink = math.max(2.5, (9 - size * 0.6) / perks.glide)
	return { speed = speed, sink = sink }
end

-- Event kites (#981): while the EventKite attribute names one of the spec's `event.kites`, the
-- player flies that kite's look and its perk folds on top of the tier's. Keyed on `id`. Kites
-- of the spec's other `events` (#1017) count too: every event kite is kept after its event.
function KiteTiers.eventKite(config: any, id: any): any?
	local lists = { config.event and config.event.kites or {} }
	for _, event in config.events or {} do
		table.insert(lists, event.kites or {})
	end
	for _, kites in lists do
		for _, kite in kites do
			if kite.id == id then
				return kite
			end
		end
	end
	return nil
end

-- The tier's perks with an event kite's `jumps` folded in (the Sand-Skiff's 4 jumps, #1017).
function KiteTiers.eventPerks(perks: any, kite: any?): any
	local out = table.clone(perks)
	out.jumps = math.max(out.jumps, kite and kite.jumps or 1)
	return out
end

-- The tier glide with an event kite's `glideSpeed` and `sink` multipliers (Hammer, Cloak).
function KiteTiers.eventGlide(glide: { speed: number, sink: number }, kite: any?)
	return {
		speed = glide.speed * (kite and kite.glideSpeed or 1),
		sink = glide.sink * (kite and kite.sink or 1),
	}
end

-- The Frisbee's landing bounce: a fall of more than BOUNCE_DROP studs (or any landing mid-chain)
-- bounces up at `bounce` x the jump velocity, up to `bounces` times. Returns the upward speed
-- (nil for no bounce) and the chain count after this landing; a landing that does not bounce
-- ends the chain.
KiteTiers.BOUNCE_DROP = 8
function KiteTiers.bounce(kite: any?, jumpVelocity: number, chain: number, drop: number)
	if not (kite and kite.bounce) or chain >= (kite.bounces or 0) then
		return nil, 0
	end
	if chain == 0 and drop <= KiteTiers.BOUNCE_DROP then
		return nil, 0
	end
	return jumpVelocity * kite.bounce, chain + 1
end

-- The Hammer's dive: pressing jump again within DIVE_WINDOW s of gliding drops at DIVE studs/s.
KiteTiers.DIVE, KiteTiers.DIVE_WINDOW = 140, 0.4
function KiteTiers.canDive(kite: any?, sinceGlide: number): boolean
	return kite ~= nil and kite.dive == true and sinceGlide <= KiteTiers.DIVE_WINDOW
end

-- A tier's folded abilities as the card shows them ("speed x1.4 · jumps 3 · glide").
function KiteTiers.abilityText(index: number): string
	local p = KiteTiers.perksFor(index)
	local parts = {}
	if p.speed > 1 then
		table.insert(parts, `speed x{p.speed}`)
	end
	if p.jumps > 1 then
		table.insert(parts, `{p.jumps} jumps`)
	end
	if p.jump > 1 then
		table.insert(parts, `jump x{p.jump}`)
	end
	if p.glide > 1 then
		table.insert(parts, `glide x{p.glide}`)
	end
	return if #parts > 0 then table.concat(parts, " · ") else KiteTiers.TEXT.first
end

-- Where your kite flies while it carries you (#1164): ahead along the camera, a little to the
-- side and above, as (ahead, side, up) studs at kite scale `scale`. Low and forward enough that
-- the default third-person camera keeps it in the lower half of the top band, clear of the HUD
-- along the top of a phone, instead of filling the top of the screen straight overhead.
KiteTiers.CARRY = table.freeze({ ahead = 10, side = 3, up = 6, perScale = 1.2 })
function KiteTiers.carry(scale: number): (number, number, number)
	local c = KiteTiers.CARRY
	return c.ahead, c.side, c.up + scale * c.perScale
end

-- Where a kite flies when it isn't carrying you (#1170): (drawn size, studs ahead, studs up) at
-- tier scale `scale`. Your own flies smaller, on a longer line and a little higher, so it frames
-- the sky instead of filling the camera; everyone else's flies as before.
KiteTiers.OWN = table.freeze({ size = 0.65, line = 1.1, lift = 2 })
local OTHERS = table.freeze({ size = 1, line = 1, lift = 0 })
function KiteTiers.fly(scale: number, mine: boolean): (number, number, number)
	local o = if mine then KiteTiers.OWN else OTHERS
	return scale * o.size, (18 + scale * 5) * o.line, 2 + scale * 1.5 + o.lift
end

return KiteTiers
