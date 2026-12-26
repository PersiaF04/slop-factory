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
			prompt = `A floating island named {zone.name}, the {height} of {#zones} areas in {name}: a wide flat walkable top with scenery around its edge, {mood}, {if zone.island
				then "floating in a starry sky"
				else ""} {style}.`,
		})
		-- Space islands (#977) have no walkway arch: their gate slot is the glowing beacon
		-- the world builds at the landing edge, same size as the built part.
		table.insert(
			pieces,
			if zone.island
				then {
					anchor = `ZoneGate:{index}`,
					tool = "mesh",
					size = { 2, 6, 2 },
					prompt = `A glowing beacon post marking the landing spot on {zone.name}: a short pillar that hums with light, {style}.`,
				}
				else {
					anchor = `ZoneGate:{index}`,
					tool = "mesh",
					size = { 2, 16, 14 },
					prompt = `An archway gate into {zone.name}: two tall pillars and a crossbeam wide enough to walk through, {style}.`,
				}
		)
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
