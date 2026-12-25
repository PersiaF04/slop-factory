--!strict
-- Original anime-style cast (#208): one character per archetype with a made-up name, a power
-- system, three moves and a deliberately overdramatic one-line backstory about something tiny.
-- Built from our own word lists with a seeded generator, then rerolled until the IP guard passes.
local IpGuard = require("./ipguard")

local Cast = {}

Cast.ARCHETYPES =
	{ "hot-headed hero", "rival", "mentor", "deadpan genius", "comic-relief sidekick" }

local FIRST =
	{ "Ren", "Kiko", "Taro", "Mizu", "Hal", "Suzu", "Oto", "Rin", "Bo", "Yuki", "Pip", "Kai" }
local LAST =
	{ "Brightpan", "Moss", "Thunderbun", "Quill", "Snackwell", "Ironsock", "Puddle", "Glow" }
local SYSTEMS = { "Toast Aura", "Static Spark", "Breeze Vein", "Pebble Pulse", "Lantern Heart" }
local VERBS = { "Crash", "Flicker", "Spiral", "Thunderclap", "Drift", "Sizzle", "Echo", "Rumble" }
local NOUNS = { "Spoon", "Comet", "Teacup", "Lantern", "Sneaker", "Noodle", "Kite", "Cushion" }
local DEEDS = {
	"once lost a staring contest to a pigeon and has trained every day since",
	"swore an eternal oath after someone took the last dumpling",
	"awakened their power while waiting for toast",
	"has never forgiven the vending machine that kept their coin",
	"climbed the tallest staircase in town to deliver one sock",
}

-- Small seeded generator (Park-Miller) so a seed always gives the same cast.
local function rng(seed: number): (list: { string }) -> string
	local state = seed % 2147483646 + 1
	return function(list)
		state = state * 48271 % 2147483647
		return list[state * #list // 2147483647 + 1] -- high bits: the low ones repeat
	end
end

export type Character = {
	archetype: string,
	name: string,
	powerSystem: string,
	moves: { string },
	backstory: string,
}

local function roll(pick: (list: { string }) -> string, archetype: string): Character
	local name = `{pick(FIRST)} {pick(LAST)}`
	local moves = {}
	while #moves < 3 do
		local move = `{pick(VERBS)} {pick(NOUNS)}`
		if not table.find(moves, move) then
			table.insert(moves, move)
		end
	end
	return {
		archetype = archetype,
		name = name,
		powerSystem = pick(SYSTEMS),
		moves = moves,
		backstory = `{name}, the {archetype}, {pick(DEEDS)}.`,
	}
end

-- One character per archetype, names unique, every one passing the IP guard.
function Cast.generate(seed: number, blocklist: { string }): { Character }
	local pick, cast, names = rng(seed), {}, {}
	for _, archetype in Cast.ARCHETYPES do
		local character = roll(pick, archetype)
		while names[character.name] or #IpGuard.check(character, blocklist) > 0 do
			character = roll(pick, archetype)
		end
		names[character.name] = true
		table.insert(cast, character)
	end
	return cast
end

return Cast
