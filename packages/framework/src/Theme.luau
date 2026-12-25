--!strict
-- HUD theme (#778): one look for every game, derived from the spec's palette rather than a
-- hand-tuned file per template. Colours stay hex strings so Lune specs can check the tokens
-- without a Roblox runtime; Ui.luau turns them into Color3 when it builds instances.

local Style = require("./Style")

export type Palette = { primary: string, accent: string, secondary: string? }

export type Theme = {
	primary: string,
	accent: string,
	secondary: string, -- primary lightened for gradient tops
	shade: string, -- dark fill for panels and the icon column
	outline: string, -- near-black stroke on buttons, pills and text
	ink: string, -- text colour, always light
	font: string, -- Enum.Font name; rounded and bold per the preset
	corner: number, -- px UICorner radius at scale 1 (chunky: ~0.25 of a 44 px button)
	stroke: number, -- px UIStroke thickness on buttons and pills
	shadow: number, -- px drop-shadow offset below buttons
	text: { small: number, body: number, title: number }, -- px at scale 1
}

local Theme = {}

-- Lighten a #rrggbb colour toward white by `f` (0..1). String math, no runtime needed.
local function lift(hex: string, f: number): string
	local r = tonumber(hex:sub(2, 3), 16) or 0
	local g = tonumber(hex:sub(4, 5), 16) or 0
	local b = tonumber(hex:sub(6, 7), 16) or 0
	local function mix(c: number)
		return math.floor(c + (255 - c) * f + 0.5)
	end
	return string.format("#%02x%02x%02x", mix(r), mix(g), mix(b))
end

-- Darken a #rrggbb colour toward black by `f` (0..1).
local function shade(hex: string, f: number): string
	local r = tonumber(hex:sub(2, 3), 16) or 0
	local g = tonumber(hex:sub(4, 5), 16) or 0
	local b = tonumber(hex:sub(6, 7), 16) or 0
	local function mix(c: number)
		return math.floor(c * (1 - f) + 0.5)
	end
	return string.format("#%02x%02x%02x", mix(r), mix(g), mix(b))
end

-- The theme for a spec palette and Style preset (default classic). No grey anywhere: every
-- surface is the palette lightened or darkened, text is near-white on a dark stroke.
function Theme.fromSpec(palette: Palette, style: Style.Preset?): Theme
	local preset = style or Style.get("classic")
	return {
		primary = palette.primary,
		accent = palette.accent,
		secondary = palette.secondary or lift(palette.primary, 0.35),
		shade = shade(palette.primary, 0.82),
		outline = shade(palette.primary, 0.9),
		ink = "#ffffff",
		font = preset.font,
		corner = 11, -- ~0.25 of a 44 px button
		stroke = 3,
		shadow = 4,
		text = {
			small = Style.text(preset, "small"),
			body = Style.text(preset, "body"),
			title = Style.text(preset, "title"),
		},
	}
end

-- Thousands separators never appear in the HUD; counters abbreviate (1.2K, 3.4M, 5.6B).
function Theme.abbrev(n: number): string
	for _, u in
		{ { unit = 1e9, suffix = "B" }, { unit = 1e6, suffix = "M" }, { unit = 1e3, suffix = "K" } }
	do
		if n >= u.unit then
			local v = n / u.unit
			return (v >= 100 and `{math.floor(v + 0.5)}` or `{math.floor(v * 10 + 0.5) / 10}`)
				.. u.suffix
		end
	end
	return `{math.floor(n + 0.5)}`
end

Theme.lift, Theme.shade = lift, shade
return Theme
