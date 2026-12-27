--!strict
-- Simulator art-kit prompts (#756): one piece per anchor the world builder places (World.luau),
-- each sized to the box that anchor fills there, so a generated model drops in where the
-- placeholder parts stood. Read by tools/factory/art/prompts.luau, not shipped in the place.
local World = require("./src/server/World")

local Art = {}

function Art.pieces(spec: any, kit: any): { any }
	local style, name, plaza = kit.style(spec), spec.name, World.PLAZA
	local pieces = {
		{
			anchor = "Spawn",
			tool = "procedural",
			size = { 8, 1, 8 },
			prompt = `A round spawn pad at the heart of the {name} plaza, {style}.`,
		},
		{
			anchor = "Plaza",
			tool = "scene",
			size = { plaza, World.STEP.y, plaza },
			prompt = `A floating starting island for {name}: a flat paved plaza on a rocky underside with tufts of grass and a few small props at its rim, {style}.`,
		},
		{
			anchor = "TrainPad",
			tool = "procedural",
			size = { 12, 1, 12 },
			prompt = `A glowing square training pad where players build up {spec.train.currency}, {style}.`,
		},
		{
			anchor = "HatchStation",
			tool = "mesh",
			size = { 6, 9, 6 },
			prompt = `A stone pedestal holding the {spec.egg.name}, a big speckled egg with a faint glow, {style}.`,
		},
		{
			anchor = "Shop",
			tool = "mesh",
			size = { 12, 9, 6 },
			prompt = `A small market stall with a wooden counter, two posts and a striped awning, {style}.`,
		},
	}
	local zones = spec.zones
	for index, zone in zones do
		local height = if index == 1 then "lowest" elseif index == #zones then "highest" else "next"
		local mood = if index == 1 then "gentle and welcoming" else "wilder than the last"
		table.insert(pieces, {
			anchor = `Zone:{index}`,
			tool = "scene",
			size = { World.PAD, World.STEP.y, World.PAD },
			prompt = `A floating island named {zone.name}, the {height} of {#zones} areas in {name}: a wide flat walkable top with scenery around its edge, {mood}, {style}.`,
		})
		table.insert(pieces, {
			anchor = `ZoneGate:{index}`,
			tool = "mesh",
			size = { 2, 16, 14 },
			prompt = `An archway gate into {zone.name}: two tall pillars and a crossbeam wide enough to walk through, {style}.`,
		})
	end
	-- #1568: the store icon and thumbnails, `image` pieces sized in pixels; each anchor names
	-- the spec's `assets` key, and `factory assets` uploads art/store/<key>.png for it.
	local hub =
		`the floating {name} hub island far below: a round paved plaza with a glowing training pad, an egg on a stone pedestal and a striped market stall, the {zones[1].name} island drifting beyond`
	local shots = {
		icon = `A square game icon for {name}: one cheerful paper kite with a long ribbon tail swooping up through soft round clouds, a small round sky critter riding the tail, a few bold shapes that still read at 50 pixels`,
		thumbnail = `A wide 16:9 game thumbnail for {name}: a player's blocky avatar flying with a paper kite, body stretched out along the glide under it, arms up on the bar and legs trailing, over {hub}`,
		thumbnailHatch = `A wide 16:9 game thumbnail for {name}: the hatch reveal, a big speckled {spec.egg.name} cracking open on its stone pedestal in a burst of light and paper confetti, a tiny round sky critter popping out, the player's blocky avatar cheering beside it`,
	}
	for _, event in spec.events or {} do
		if event.wurm and not shots.thumbnailWurm then
			shots.thumbnailWurm =
				`A wide 16:9 game thumbnail for {name}, from its {event.name} event: the Mega-Wurm breach, a huge goofy friendly worm with a rounded patchwork-paper body and big button eyes bursting up out of golden sand dunes in a spray of sand, glowing hoops around its head, paper kites with blocky avatars circling it; silly, not scary`
		end
	end
	for key, shot in shots do
		table.insert(pieces, {
			anchor = `Store:{key}`,
			tool = "image",
			size = if key == "icon" then { 512, 512 } else { 1920, 1080 },
			prompt = `{shot}, bright sunny sky, {style}, no existing characters, memes or brands.`,
		})
	end
	for _, pet in spec.collection.collectibles do
		table.insert(pieces, {
			anchor = `Pet:{pet.id}`,
			tool = "mesh",
			size = { 2, 2, 2 },
			prompt = `A small {string.lower(pet.rarity)} companion creature called {pet.name} that floats beside its owner, its look drawn only from that name, {style}.`,
		})
	end
	return pieces
end

return Art
