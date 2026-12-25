--!strict
-- WCAG contrast for theme colours ("#rrggbb"). HUD text on a theme colour uses
-- Contrast.textOn, and the palette gate (tests/Palette.spec.luau) checks every spec's theme.

local Contrast = {}

-- WCAG 2 minimum for normal text.
Contrast.MIN_TEXT = 4.5

-- Red, green and blue in [0, 1], or nil for anything but "#rrggbb".
function Contrast.parse(hex: string): { number }?
	local r, g, b = string.match(hex, "^#(%x%x)(%x%x)(%x%x)$")
	if not r then
		return nil
	end
	return {
		tonumber(r, 16) :: number / 255,
		tonumber(g, 16) :: number / 255,
		tonumber(b, 16) :: number / 255,
	}
end

-- WCAG relative luminance.
function Contrast.luminance(hex: string): number
	local rgb = assert(Contrast.parse(hex), `not a #rrggbb colour: {hex}`)
	local linear = {}
	for i, c in rgb do
		linear[i] = if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * linear[1] + 0.7152 * linear[2] + 0.0722 * linear[3]
end

-- Contrast ratio from 1 (same) to 21 (black on white), order-free.
function Contrast.ratio(a: string, b: string): number
	local la, lb = Contrast.luminance(a), Contrast.luminance(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

-- Black or white, whichever reads better on `background`.
function Contrast.textOn(background: string): string
	local black = Contrast.ratio(background, "#000000")
	return if black >= Contrast.ratio(background, "#ffffff") then "#000000" else "#ffffff"
end

-- Problems with a theme's text contrast, each naming the field. Text drawn on primary and
-- accent uses `theme.text` when the spec sets one, otherwise Contrast.textOn.
function Contrast.check(theme: { [string]: string }): { string }
	local problems = {}
	for _, field in { "primary", "accent", "text" } do
		if theme[field] ~= nil and not Contrast.parse(theme[field]) then
			table.insert(problems, `theme.{field}: not a #rrggbb colour`)
		end
	end
	if #problems > 0 then
		return problems
	end
	for _, field in { "primary", "accent" } do
		local text = theme.text or Contrast.textOn(theme[field])
		local ratio = Contrast.ratio(theme[field], text)
		if ratio < Contrast.MIN_TEXT then
			table.insert(
				problems,
				string.format("theme.%s: text contrast %.2f:1 is under 4.5:1", field, ratio)
			)
		end
	end
	return problems
end

return Contrast
