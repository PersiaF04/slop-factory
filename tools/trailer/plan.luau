--!strict
-- Turns a game spec into a vertical (9:16) trailer plan for the Remotion composition: timed
-- shots at 30 fps, 15-30 s long. All text comes from the game's own spec or generic genre
-- lines; it never names another game.
local Contrast = require("../../packages/framework/src/Contrast")

export type Shot = {
	kind: string,
	from: number,
	frames: number,
	text: string,
	clip: string?,
	beat: string?,
	cue: string?,
	start: number?,
}
export type Trailer = {
	fps: number,
	width: number,
	height: number,
	durationInFrames: number,
	title: string,
	colors: { primary: string, accent: string },
	search: string,
	-- Captions burned under every shot (the voice-over line, for viewers on mute): solid
	-- background, text colour picked by Contrast.textOn so it clears WCAG 4.5:1.
	captions: { color: string, background: string },
	shots: { Shot },
}

local FPS, SHOT = 30, 90 -- every shot runs 3 s

-- Generic genre hooks; three per template keeps every trailer at 15 s or more.
local HOOKS: { [string]: { string } } = {
	simulator = { "Tap to train", "Hatch rare pets", "Rebirth for huge boosts" },
	tycoon = { "Build your own empire", "Earn while you're away", "Rebirth and grow faster" },
	obby = { "Jump. Climb. Don't fall.", "Beat every stage", "Race your friends to the top" },
	collector = { "Collect them all", "Guard your base", "Trade for legendaries" },
	grow = { "Plant your plot", "Grow rare crops", "Harvest and sell" },
	tame = { "Find wild creatures", "Tame them", "Bond and explore" },
	defense = { "Place your units", "Hold every wave", "Upgrade and summon" },
}
local CAPTION_BACKGROUND = "#101418"
local FALLBACK = { "Play with friends", "Unlock everything", "Become the best" }

local Plan = {}

-- Rarest collectibles first: the last items in a spec's collection are the rarest.
local function cast(spec: any): { string }
	local items = spec.collection and spec.collection.items or {}
	local names = {}
	for i = #items, math.max(1, #items - 2), -1 do
		table.insert(names, items[i].name)
	end
	return names
end

-- Burned into every shot: links in Shorts descriptions don't click, so viewers search the
-- exact title. Quoted so the name reads as one search term.
-- "Ad" for a paid series (the spec's promo.paid), burned into every frame; nil otherwise.
function Plan.ad(spec: any): string?
	return if spec.promo and spec.promo.paid == true then "Ad" else nil
end

function Plan.search(name: string): string
	return `Search "{name}" on Roblox`
end

function Plan.build(spec: any): Trailer
	local shots: { Shot } = {}
	local function add(kind: string, text: string, clip: string?)
		table.insert(
			shots,
			{ kind = kind, from = #shots * SHOT, frames = SHOT, text = text, clip = clip }
		)
	end
	-- Open on the peak moment: the "peak" capture plays behind the title from frame 0.
	add("title", spec.name, "peak")
	for i, hook in HOOKS[spec.template] or FALLBACK do
		add("hook", hook, `hook-{i}`)
	end
	local names = cast(spec)
	if #names > 0 then
		add("cast", table.concat(names, " · "))
	end
	add("cta", `Play {spec.name} on Roblox`)
	local theme = spec.theme or {}
	return {
		fps = FPS,
		width = 1080,
		height = 1920,
		durationInFrames = #shots * SHOT,
		title = spec.name,
		search = Plan.search(spec.name),
		ad = Plan.ad(spec),
		captions = { color = Contrast.textOn(CAPTION_BACKGROUND), background = CAPTION_BACKGROUND },
		colors = { primary = theme.primary or "#4dabf7", accent = theme.accent or "#ffd43b" },
		shots = shots,
	}
end

return Plan
