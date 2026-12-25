--!strict
-- Visual style presets (#208). A spec's `style` (default "classic") picks the tokens every HUD
-- and effect reads, so one template can ship as a classic or an anime-styled game. The anime
-- preset uses genre conventions only (bold outlines, speed lines, impact frames, auras, title
-- cards) and original glyph accents, never real kanji or any series' look.
-- Spacing, corners, strokes and text sizes derive from one base `unit` per preset (#589; the
-- base-unit idea adapted from loneka/onyx-ui, MIT, Copyright (c) 2024 Avafe; no code taken).

local Contrast = require("./Contrast")
local Layout = require("./device/Layout")

export type Aura = { color: string, size: number, rate: number } -- studs, particles per second

export type Preset = {
	font: string, -- Enum.Font name
	unit: number, -- base spacing in px at UIScale 1; every size token is a multiple of it
	outline: number, -- UIStroke thickness, px
	transition: { kind: "fade" | "speedLines", seconds: number },
	impactFrame: number, -- seconds of freeze-flash on a big hit; 0 for none
	accents: "none" | "glyphs", -- original glyph shapes behind headings
	auras: { Aura }, -- by power tier, weakest first
	titleCard: { maxChance: number, seconds: number, background: string },
}

local Style = {}

Style.PRESETS = {
	classic = {
		font = "FredokaOne",
		unit = 8,
		outline = 2,
		transition = { kind = "fade", seconds = 0.25 },
		impactFrame = 0,
		accents = "none",
		auras = { { color = "#ffd43b", size = 3, rate = 8 } },
		titleCard = { maxChance = 0.001, seconds = 1.5, background = "#1c1c80" },
	},
	anime = {
		font = "Bangers",
		unit = 10, -- chunkier panels to match the bold outlines
		outline = 4,
		transition = { kind = "speedLines", seconds = 0.35 },
		impactFrame = 0.08,
		accents = "glyphs",
		auras = {
			{ color = "#74c0fc", size = 3, rate = 12 },
			{ color = "#ffd43b", size = 5, rate = 24 },
			{ color = "#f03e3e", size = 7, rate = 40 },
		},
		titleCard = { maxChance = 0.01, seconds = 2.5, background = "#000000" },
	},
} :: { [string]: Preset }

Style.NAMES = { "classic", "anime" }

function Style.get(name: string?): Preset
	local preset = Style.PRESETS[name or "classic"]
	assert(preset, `unknown style {name}`)
	return preset
end

-- Roblox violence label per audience tier (tools/factory/audience.luau keeps the full table;
-- tests/Style.spec.luau checks the two agree). Games run without the factory, so the
-- framework keeps its own copy of the one field it needs.
Style.VIOLENCE = { ["all-ages"] = "mild", teen = "moderate", mature = "strong" }

-- The preset for a style at an audience tier (default all-ages). At mild violence the
-- effects are toned down: shorter impact frames and title cards, no red auras. Teen and up
-- get the full shounen-style effects.
function Style.forAudience(name: string?, audience: string?): Preset
	local preset = Style.get(name)
	local violence = Style.VIOLENCE[audience or "all-ages"]
	assert(violence, `unknown audience {audience}`)
	if violence ~= "mild" then
		return preset
	end
	local toned = table.clone(preset)
	toned.impactFrame = math.min(preset.impactFrame, 0.04)
	toned.titleCard = table.clone(preset.titleCard)
	toned.titleCard.seconds = math.min(preset.titleCard.seconds, 2)
	toned.auras = {}
	for i, aura in preset.auras do
		toned.auras[i] = if aura.color == "#f03e3e"
			then { color = "#ffa94d", size = aura.size, rate = aura.rate }
			else aura
	end
	return toned
end

-- Named spring presets per kind of motion (#580; named spring configs are an idea adapted
-- from littensy/ripple, MIT, Copyright (c) 2025 littensy): damping ratio and frequency in Hz
-- for framework Spring. `bar` is critically damped, so a filling bar never overshoots.
export type Motion = { damping: number, frequency: number }
Style.MOTION = {
	pop = { damping = 0.5, frequency = 4 },
	panel = { damping = 0.8, frequency = 3 },
	bar = { damping = 1, frequency = 2 },
	toast = { damping = 0.75, frequency = 2.5 },
} :: { [string]: Motion }

-- Size tokens, in px. `scale` is Layout.scale for the viewport (default 1: a panel under a
-- UIScale already gets it from Roblox). Text sizes are multiples of the unit per level and
-- never drop below the phone floor (Layout.MIN_TEXT).
Style.TEXT_STEPS = { small = 1.75, body = 2.25, title = 3 }

function Style.space(preset: Preset, n: number, scale: number?): number
	return preset.unit * n * (scale or 1)
end

function Style.corner(preset: Preset, scale: number?): number
	return preset.unit * (scale or 1)
end

function Style.stroke(preset: Preset, scale: number?): number
	return preset.unit / 4 * (scale or 1)
end

function Style.text(preset: Preset, level: "small" | "body" | "title", scale: number?): number
	local step = Style.TEXT_STEPS[level]
	assert(step, `unknown text level {level}`)
	return math.max(Layout.MIN_TEXT, math.floor(preset.unit * step * (scale or 1) + 0.5))
end

-- Whether rolling something this rare (chance 0-1) gets a full-screen title-card reveal.
function Style.showsTitleCard(preset: Preset, chance: number): boolean
	return chance <= preset.titleCard.maxChance
end

-- Aura for a power tier (1 = weakest); tiers past the last reuse the strongest.
function Style.aura(preset: Preset, tier: number): Aura
	return preset.auras[math.clamp(tier, 1, #preset.auras)]
end

-- Title-card text colour with WCAG contrast on its background.
function Style.titleText(preset: Preset): string
	return Contrast.textOn(preset.titleCard.background)
end

return Style
