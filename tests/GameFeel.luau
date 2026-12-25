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

-- All client source of a template, joined.
function GameFeel.client(template: string): string
	local dir, parts = `templates/{template}/src/client`, {}
	for _, file in fs.readDir(dir) do
		table.insert(parts, fs.readFile(`{dir}/{file}`))
	end
	return table.concat(parts, "\n")
end

return GameFeel
