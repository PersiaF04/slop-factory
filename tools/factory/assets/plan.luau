--!strict
-- Which assets a game needs, per template. Prompts describe generic sounds for the game's
-- own theme name; they never reference another game.

export type Sound = { key: string, prompt: string, seconds: number }
-- A `scene` image is uploaded only from committed art (art/store/<key>.png), never drawn.
export type Image = { key: string, width: number, height: number, scene: boolean? }
export type Plan = { sounds: { Sound }, images: { Image } }

local SOUNDS: { [string]: { { string } } } = {
	simulator = {
		{ "train", "a quick airy whoosh, light and satisfying, for tapping to train" },
		{ "hatch", "an egg cracking open followed by a sparkly reveal chime" },
		{ "rebirth", "a rising magical chime that resolves on a bright chord" },
		{
			"rushTap",
			"a goofy rubbery squeak-boing, light and silly, for a ridiculous winner aura",
		},
		{ "crinkle", "a short soft paper crinkle and flap, like tapping a paper kite" }, -- #1136
	},
	obby = {
		{ "checkpoint", "a bright two-note ding for reaching a checkpoint" },
		{ "skip", "a fast upward swoosh" },
		{ "finish", "a short cheerful victory fanfare" },
	},
}

local Plan = {}

function Plan.build(spec: any): Plan
	local sounds = {}
	for _, entry in SOUNDS[spec.template] or {} do
		table.insert(sounds, {
			key = entry[1],
			prompt = `Video game sound effect for "{spec.name}": {entry[2]}. No music, no voice.`,
			seconds = 1.5,
		})
	end
	-- A `wurm` event's boss bellows as it surfaces (#1164): only the games that run one pay
	-- for the generation. The cue lands as `sfx_wurmRoar` and stays silent until uploaded.
	for _, e in spec.events or {} do
		if e.wurm then
			table.insert(sounds, {
				key = "wurmRoar",
				prompt = `Video game sound effect for "{spec.name}": a deep guttural desert wurm bellow, a sandy rumble rising into a roar. No music, no voice.`,
				seconds = 3,
			})
			break
		end
	end
	local images = {
		{ key = "icon", width = 512, height = 512 },
		{ key = "thumbnail", width = 1920, height = 1080 },
	}
	-- #1134: the simulator's menus draw on a 9-slice torn-paper card (client/ui/PaperPanel).
	if spec.template == "simulator" then
		table.insert(images, { key = "paperPanel", width = 256, height = 256 })
		-- #1427: the loading screen's drifting clouds (first/LoadingSky), one torn-paper puff.
		table.insert(images, { key = "paperCloud", width = 512, height = 256 })
		-- #1568: the store's scene thumbnails, the same `Store:<key>` pieces as art.luau lists.
		table.insert(images, { key = "thumbnailHatch", width = 1920, height = 1080, scene = true })
		for _, event in spec.events or {} do
			if event.wurm then
				table.insert(
					images,
					{ key = "thumbnailWurm", width = 1920, height = 1080, scene = true }
				)
				break
			end
		end
	end
	return { sounds = sounds, images = images }
end

return Plan
