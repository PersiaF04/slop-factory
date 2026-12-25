--!strict
-- Layout presets and safe-area maths. Pure numbers, so Lune can test them.

export type Preset = {
	textSize: number, -- base text size before UIScale
	minText: number, -- floor for UITextSizeConstraint.MinTextSize
	minTouch: number, -- smallest interactive element, in points
}

export type Rect = { x: number, y: number, width: number, height: number }
export type Vec = { X: number, Y: number }

local Layout = {}

Layout.MIN_TOUCH = 44
Layout.MIN_TEXT = 14
Layout.REFERENCE_SHORT_SIDE = 720 -- UIScale is 1 at this short side

Layout.PRESETS = {
	phonePortrait = { textSize = 18, minText = Layout.MIN_TEXT, minTouch = Layout.MIN_TOUCH },
	phoneLandscape = { textSize = 18, minText = Layout.MIN_TEXT, minTouch = Layout.MIN_TOUCH },
	tablet = { textSize = 20, minText = Layout.MIN_TEXT, minTouch = Layout.MIN_TOUCH },
	desktop = { textSize = 18, minText = 12, minTouch = 0 },
	console = { textSize = 28, minText = 22, minTouch = 0 }, -- 10-foot: read from the sofa
} :: { [string]: Preset }

-- UIScale for a viewport: tied to the short side, clamped so phones stay legible.
function Layout.scale(viewport: Vec): number
	local short = math.min(viewport.X, viewport.Y)
	return math.clamp(short / Layout.REFERENCE_SHORT_SIDE, 0.6, 1.5)
end

-- On-screen text size for a preset at a viewport; never below the preset's floor.
function Layout.textSize(presetName: string, viewport: Vec): number
	local preset = Layout.PRESETS[presetName]
	assert(preset, `unknown layout preset {presetName}`)
	return math.max(preset.minText, math.floor(preset.textSize * Layout.scale(viewport) + 0.5))
end

-- The part of the screen free of the top bar and notches. `topLeft` and `bottomRight` are
-- insets in points (GuiService:GetGuiInset plus the device safe-area insets).
function Layout.safeArea(viewport: Vec, topLeft: Vec, bottomRight: Vec): Rect
	local width = math.max(0, viewport.X - topLeft.X - bottomRight.X)
	local height = math.max(0, viewport.Y - topLeft.Y - bottomRight.Y)
	return { x = topLeft.X, y = topLeft.Y, width = width, height = height }
end

return Layout
