--!strict
-- On-screen layout check for the #295 Devices bar. A template declares its HUD as slots
-- (src/shared/Slots.luau): a Scale size and position, an anchor point, `tap` for touch targets
-- and an optional `step` and `count` for a stack. A slot that declares `text` (its longest line
-- in characters and its line count) is measured: it must hold that text on one line per line at
-- the screen's smallest text size, and must not overlap another measured slot unless both name
-- the same `group` (alternatives the client shows one at a time). Fit lays them out the way a ScreenGui
-- with ScreenInsets = CoreUISafeInsets does (inside the notch and top-bar insets) and
-- reports what overflows or is too small to tap. Pure numbers, so Lune runs it in CI.
local Layout = require("./Layout")

export type Slot = {
	size: { number },
	pos: { number },
	anchor: { number },
	tap: boolean?,
	step: { number }?,
	count: number?,
	text: { number }?, -- { longest line in characters, lines }
	group: string?,
	-- An open menu card or a pop-up: drawn over the HUD while it shows, so it may cover HUD
	-- slots; it still has to fit the safe area and its text, and overlays may not cover each other.
	overlay: boolean?,
}
export type Screen = {
	viewport: Layout.Vec,
	topLeft: Layout.Vec,
	bottomRight: Layout.Vec,
	touch: boolean,
	minText: number, -- smallest text size the screen's UITextSizeConstraint allows
	measuredOnly: boolean?, -- lays out measured slots only (#722 added these screens)
}

local Fit = {}

-- Phone and tablet keep a notch or status bar plus the 58 pt top bar clear; the console
-- keeps a 5% TV title-safe margin plus the top bar.
-- keeps a 5% TV title-safe margin plus the top bar. A landscape phone keeps its notch clear
-- on both sides; a laptop keeps only the top bar.
local function makeScreen(
	x: number,
	y: number,
	inset: Layout.Vec,
	bottom: number,
	preset: string,
	measuredOnly: boolean?
): Screen
	local far, min = { X = inset.X, Y = bottom }, Layout.PRESETS[preset].minText
	return {
		viewport = { X = x, Y = y },
		topLeft = inset,
		bottomRight = far,
		touch = Layout.PRESETS[preset].minTouch > 0,
		minText = min,
		measuredOnly = measuredOnly,
	}
end
Fit.SCREENS = {
	phone = makeScreen(390, 844, { X = 0, Y = 47 + 58 }, 34, "phonePortrait"),
	landscape = makeScreen(844, 390, { X = 47, Y = 58 }, 21, "phoneLandscape", true),
	tablet = makeScreen(1024, 768, { X = 0, Y = 24 + 58 }, 20, "tablet"),
	-- An upright tablet (#1197): portrait beyond the phone, measured slots only.
	tabletPortrait = makeScreen(768, 1024, { X = 0, Y = 24 + 58 }, 20, "tablet", true),
	laptop = makeScreen(1366, 768, { X = 0, Y = 58 }, 0, "desktop", true),
	console = makeScreen(1920, 1080, { X = 96, Y = 54 + 58 }, 54, "console"),
} :: { [string]: Screen }
Fit.ORDER = { "phone", "landscape", "tablet", "tabletPortrait", "laptop", "console" }
-- Text at size s: a glyph averages GLYPH * s wide plus PAD left and right (the stroke and
-- corner inset), and a line is LINE * s tall, its leading included (no vertical padding:
-- a TextLabel has none). Any shared area over EPSILON px, float noise, is an overlap.
Fit.GLYPH, Fit.LINE, Fit.PAD, Fit.EPSILON = 0.6, 1.25, 4, 1e-6

local function overlaps(a: Layout.Rect, b: Layout.Rect): boolean
	local w = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
	local h = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
	return w > Fit.EPSILON and h > Fit.EPSILON
end

-- The slot's i-th position in Scale (a stack moves by `step` per item).
local function at(slot: Slot, i: number): (number, number)
	local step: { number } = slot.step or { 0, 0 }
	return slot.pos[1] + step[1] * (i - 1), slot.pos[2] + step[2] * (i - 1)
end

-- Pixel rect of the slot's i-th item inside `area`.
function Fit.rect(slot: Slot, area: Layout.Rect, i: number?): Layout.Rect
	local x, y = at(slot, i or 1)
	local width, height = slot.size[1] * area.width, slot.size[2] * area.height
	return {
		x = area.x + x * area.width - slot.anchor[1] * width,
		y = area.y + y * area.height - slot.anchor[2] * height,
		width = width,
		height = height,
	}
end

-- Findings for every slot on one screen: no anchor, outside the safe area, or a tap
-- target under Layout.MIN_TOUCH on a touch screen.
function Fit.check(slots: { [string]: Slot }, screenName: string): { string }
	local screen = Fit.SCREENS[screenName]
	local area = Layout.safeArea(screen.viewport, screen.topLeft, screen.bottomRight)
	local names, findings = {}, {}
	for name in slots do
		table.insert(names, name)
	end
	table.sort(names)
	local measured: { { label: string, rect: Layout.Rect, slot: Slot } } = {}
	for _, name in names do
		local slot = slots[name]
		if screen.measuredOnly and not slot.text then
			continue
		end
		if not slot.anchor then
			table.insert(findings, `{screenName} {name}: no anchor point`)
			continue
		end
		for i = 1, slot.count or 1 do
			local r, label = Fit.rect(slot, area, i), if slot.count then `{name}[{i}]` else name
			local right, bottom = area.x + area.width + 0.5, area.y + area.height + 0.5
			if
				r.x < area.x - 0.5
				or r.y < area.y - 0.5
				or r.x + r.width > right
				or r.y + r.height > bottom
			then
				table.insert(findings, `{screenName} {label}: overflows the safe area`)
			end
			local small = r.width < Layout.MIN_TOUCH or r.height < Layout.MIN_TOUCH
			if slot.tap and screen.touch and small then
				local size = `{math.floor(r.width)}x{math.floor(r.height)}`
				table.insert(findings, `{screenName} {label}: touch target {size} under 44`)
			end
			if slot.text then
				local s, chars, lines = screen.minText, slot.text[1], slot.text[2] or 1
				local fits = r.width >= chars * Fit.GLYPH * s + 2 * Fit.PAD
				if not fits or r.height < lines * Fit.LINE * s then
					table.insert(
						findings,
						`{screenName} {label}: clips {chars}x{lines} text at {s}`
					)
				end
				for _, other in measured do
					local shared = slot.group and slot.group == other.slot.group
					local covers = (slot.overlay == true) ~= (other.slot.overlay == true)
					if not shared and not covers and overlaps(r, other.rect) then
						table.insert(findings, `{screenName} {other.label} overlaps {label}`)
					end
				end
				table.insert(measured, { label = label, rect = r, slot = slot })
			end
		end
	end
	return findings
end

-- Findings on every screen, in Fit.ORDER.
-- `orientation` "landscape" skips the upright screens: a game locked to landscape (its
-- StarterGui.ScreenOrientation, applied from the template's shared/Orientation) never shows them.
function Fit.audit(slots: { [string]: Slot }, orientation: string?): { string }
	local all = {}
	for _, screenName in Fit.ORDER do
		local s = Fit.SCREENS[screenName]
		if orientation == "landscape" and s.viewport.Y > s.viewport.X then
			continue
		end
		local found = Fit.check(slots, screenName)
		table.move(found, 1, #found, #all + 1, all)
	end
	return all
end

-- Places a client instance at the slot's i-th item: Scale size, position and anchor.
function Fit.apply(instance: any, slot: Slot, i: number?): any
	local x, y = at(slot, i or 1)
	instance.Size = UDim2.fromScale(slot.size[1], slot.size[2])
	instance.Position = UDim2.fromScale(x, y)
	instance.AnchorPoint = Vector2.new(slot.anchor[1], slot.anchor[2])
	return instance
end

return Fit
