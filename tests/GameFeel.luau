--!strict
-- Game-feel lint (#295 part 3): each template's core actions must call
-- `Feedback.play(gui, "<Action>", ...)` in its client. The scorecard reads this too.
local fs = require("@lune/fs")

local GameFeel = {}

-- The actions a player repeats most in each template.
GameFeel.CORE = {
	simulator = { "Train", "HatchEgg", "Rebirth" },
	tycoon = { "Buy", "Collect", "Rebirth" },
	obby = { "Checkpoint", "Fall", "Unlock" },
	collector = { "Grab", "Deliver", "Steal" },
	grow = { "Plant", "Harvest" },
	raise = { "Care", "Evolve" },
	tame = { "Tame" },
	rng = { "Roll" },
	defense = { "Place", "Upgrade", "WaveCleared" },
	rpg = { "UseAbility", "LevelUp" },
	fighter = { "Train", "Hit", "Transform" },
}

-- Core actions in `source` with no Feedback.play call naming them.
function GameFeel.missing(source: string, actions: { string }): { string }
	local gaps = {}
	for _, action in actions do
		if not string.find(source, `Feedback%.play%([^,]+,%s*"{action}"`) then
			table.insert(gaps, action)
		end
	end
	return gaps
end

-- All client source of a template, joined, client/ui/ and other folders included.
function GameFeel.client(template: string, dir: string?): string
	local root, parts = dir or `templates/{template}/src/client`, {}
	for _, file in fs.readDir(root) do
		local path = `{root}/{file}`
		table.insert(
			parts,
			if fs.isDir(path) then GameFeel.client(template, path) else fs.readFile(path)
		)
	end
	return table.concat(parts, "\n")
end

return GameFeel
