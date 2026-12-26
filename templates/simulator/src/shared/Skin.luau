--!strict
-- One look for every HUD node, the framework panels' too (#722): the framework Theme's font
-- (#778), a type scale from 14 to its title size, its one corner radius, and a themed fill
-- wherever Roblox's default grey would show. Colours a client set on purpose (status, glow,
-- notices) are kept: only the default fill and the default text colour are replaced.
-- Require-free like Rules: the client passes the framework Theme in and a `ui` table for the
-- Roblox values, so a Lune spec skins fake nodes.

local Skin = {}

Skin.DEFAULT_FILL = "#a3a2a5" -- Roblox's default GuiObject BackgroundColor3
Skin.DEFAULT_INK = "#1b2a35" -- Roblox's default TextColor3
Skin.MIN_CONTRAST = 4.5 -- WCAG AA for body text

local function luminance(hex: string): number
	local sum = 0
	for i, weight in { 0.2126, 0.7152, 0.0722 } do
		local c = (tonumber(hex:sub(i * 2, i * 2 + 1), 16) or 0) / 255
		c = if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
		sum += weight * c
	end
	return sum
end

-- WCAG contrast ratio of two #rrggbb colours (1 to 21).
function Skin.contrast(a: string, b: string): number
	local la, lb = luminance(a), luminance(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

-- The tokens a client skins with: the Theme for the spec palette and style preset, plus a
-- button fill that is the primary darkened until the ink on it reads at MIN_CONTRAST.
function Skin.tokens(Theme: any, palette: any, preset: any): any
	local theme = Theme.fromSpec(palette, preset)
	local button, f = theme.primary, 0
	while Skin.contrast(button, theme.ink) < Skin.MIN_CONTRAST and f < 1 do
		f += 0.05
		button = Theme.shade(theme.primary, f)
	end
	theme.button = button
	return theme
end

-- Skins one node in place. `ui`: text(node) (a label or text button?), hex(Color3) ->
-- "#rrggbb", color(hex), font(name), corner(px) -> UDim, make(className, parent).
function Skin.apply(node: any, theme: any, ui: any)
	if node:IsA("UICorner") then
		node.CornerRadius = ui.corner(theme.corner)
		return
	end
	local button, text = node:IsA("GuiButton"), ui.text(node)
	local surface = button or text or node:IsA("Frame") or node:IsA("ScrollingFrame")
	if not surface then
		return
	end
	if text then
		node.Font = ui.font(theme.font)
		if ui.hex(node.TextColor3) == Skin.DEFAULT_INK then
			node.TextColor3 = ui.color(theme.ink)
		end
		local fit = node:FindFirstChildOfClass("UITextSizeConstraint")
			or ui.make("UITextSizeConstraint", node)
		fit.MinTextSize = math.max(fit.MinTextSize, 14)
		fit.MaxTextSize = theme.text.title
	end
	if ui.hex(node.BackgroundColor3) == Skin.DEFAULT_FILL then
		node.BackgroundColor3 = ui.color(if button then theme.button else theme.shade)
	end
	node.BorderSizePixel = 0
	if node.BackgroundTransparency < 1 and not node:FindFirstChildOfClass("UICorner") then
		ui.make("UICorner", node).CornerRadius = ui.corner(theme.corner)
	end
end

return Skin
