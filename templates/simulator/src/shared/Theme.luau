--!strict
-- Paper-craft design tokens (#1132, change 2 of #1131): the one palette, stroke weights, radii
-- and type roles every Kite Rush UI module reads. No hard-coded colours or sizes in components.
-- Pure: colours are "#rrggbb" (Color3.fromHex at the call site), so Lune specs check contrast.
--
--   local Tokens = require(ReplicatedStorage.Simulator.Theme)
--   frame.BackgroundColor3 = Color3.fromHex(Tokens.base.paper)
--   label.TextColor3 = Color3.fromHex(Tokens.textOn(Tokens.base, "paper"))
--   label.FontFace, label.TextSize = Tokens.font("number", Font, Enum), Tokens.size("number", phone)
--   local look = Tokens.event(Tokens.base, "#ff6fae") -- a weekend event's derived theme

local Theme = {}

export type Tokens = {
	paper: string, -- cream panel face
	kraft: string, -- the darker sheet underneath, tabs and rows
	ink: string, -- outlines, and the dark panel surface
	chalk: string, -- text on dark surfaces
	sky: string, -- light sky blue
	skyDeep: string, -- deep sky blue, secondary buttons
	accent: string, -- the ONE main-action colour
	buy: string, -- buy / claim
	close: string, -- close / cancel
	premium: string, -- Robux and premium gold
}

Theme.base = table.freeze({
	paper = "#ffffff",
	kraft = "#5b3df5",
	ink = "#1e223c",
	chalk = "#ffffff",
	sky = "#8fd3ff",
	skyDeep = "#2457a6",
	accent = "#ff8a3d",
	buy = "#3fbf5a",
	close = "#f2555a",
	premium = "#f5c542",
} :: Tokens)

-- UIStroke thickness in px at UIScale 1: hairline seams, regular outlines, bold display text.
Theme.stroke = table.freeze({ hairline = 1, regular = 2.5, bold = 4 })
-- UICorner radius in px: small for buttons and chips, large for panels.
Theme.radius = table.freeze({ small = 8, large = 18 })

local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local BUILDER = "rbxasset://fonts/families/BuilderSans.json"
export type Role = "heading" | "number" | "label" | "body"
-- Fixed TextSize per breakpoint (no TextScaled): `phone` is the 844x390 / 390x844 size,
-- never below 14 (AGENTS.md); `size` everywhere else.
Theme.type = table.freeze({
	heading = table.freeze({ family = FREDOKA, weight = "Regular", size = 30, phone = 22 }),
	-- One step lighter than Heavy/Bold (Persia, 12-27: the thick text "needs removing").
	number = table.freeze({ family = BUILDER, weight = "Bold", size = 24, phone = 18 }),
	label = table.freeze({ family = BUILDER, weight = "SemiBold", size = 18, phone = 14 }),
	body = table.freeze({ family = BUILDER, weight = "Medium", size = 16, phone = 14 }),
})

-- The role's FontFace; pass the runtime `Font` and `Enum` (a spec passes fakes).
function Theme.font(role: Role, Font: any, Enum: any): any
	local t = Theme.type[role]
	return Font.new(t.family, Enum.FontWeight[t.weight])
end

function Theme.size(role: Role, phone: boolean?): number
	local t = Theme.type[role]
	return if phone then t.phone else t.size
end

local function channels(hex: string): (number, number, number)
	return tonumber(hex:sub(2, 3), 16) :: number,
		tonumber(hex:sub(4, 5), 16) :: number,
		tonumber(hex:sub(6, 7), 16) :: number
end

-- WCAG relative luminance of "#rrggbb".
function Theme.luminance(hex: string): number
	local r, g, b = channels(hex)
	local sum = 0
	for i, c in { r, g, b } do
		c /= 255
		c = if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
		sum += ({ 0.2126, 0.7152, 0.0722 })[i] * c
	end
	return sum
end

function Theme.contrast(a: string, b: string): number
	local la, lb = Theme.luminance(a), Theme.luminance(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

-- Ink or chalk, whichever reads better on the named surface.
function Theme.textOn(tokens: Tokens, surface: string): string
	local bg = (tokens :: any)[surface]
	return if Theme.contrast(tokens.ink, bg) >= Theme.contrast(tokens.chalk, bg)
		then tokens.ink
		else tokens.chalk
end

-- Blend `a` toward `b` by f (0..1).
function Theme.mix(a: string, b: string, f: number): string
	local ar, ag, ab = channels(a)
	local br, bg, bb = channels(b)
	local function m(x: number, y: number)
		return math.floor(x + (y - x) * f + 0.5)
	end
	return string.format("#%02x%02x%02x", m(ar, br), m(ag, bg), m(ab, bb))
end

-- A copy of `tokens` with `overrides` applied.
function Theme.derive(tokens: Tokens, overrides: { [string]: string }): Tokens
	local out = table.clone(tokens) :: any
	for k, v in overrides do
		assert(out[k], `Theme.derive: unknown token {k}`)
		out[k] = v
	end
	return out
end

-- The derived event theme: the event colour becomes the accent and tints the kraft, so a
-- weekend event restyles every component without touching component code.
function Theme.event(tokens: Tokens, colour: string): Tokens
	return Theme.derive(tokens, { accent = colour, kraft = Theme.mix(tokens.kraft, colour, 0.3) })
end

-- Zone hues (#1214): the HUD's accents per zone family, low to high. shared/ZoneTheme picks one
-- per spec zone and Theme.zone derives the tokens from it.
Theme.zoneHue = table.freeze({
	meadow = "#58b947", -- meadow greens
	cliff = "#2f8fd8", -- cliff blues
	storm = "#7a4fd0", -- storm purples
	space = "#4436aa", -- space indigo
})

Theme.TEXT_CONTRAST = 4.5 -- WCAG AA for body text

-- `hex` pushed away from mid-tone until `text` reads on it at TEXT_CONTRAST.
function Theme.legible(hex: string, text: string): string
	local toward = if Theme.luminance(text) > 0.5 then "#000000" else "#ffffff"
	local out, f = hex, 0
	while Theme.contrast(out, text) < Theme.TEXT_CONTRAST and f < 1 do
		f = math.min(f + 0.05, 1)
		out = Theme.mix(hex, toward, f)
	end
	return out
end

-- The zone theme: the sky pair tints toward the zone's hue, skyDeep stays chalk-legible and
-- sky ink-legible, so text keeps its colour (and its contrast) through a cross-fade.
function Theme.zone(tokens: Tokens, hue: string): Tokens
	return Theme.derive(tokens, {
		sky = Theme.legible(Theme.mix(tokens.sky, hue, 0.45), tokens.ink),
		skyDeep = Theme.legible(Theme.mix(hue, tokens.ink, 0.25), tokens.chalk),
	})
end

return table.freeze(Theme)
