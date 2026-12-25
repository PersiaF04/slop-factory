--!strict
-- On-screen layout check for the #295 Devices bar. A template declares its HUD as slots
-- (src/shared/Slots.luau): a Scale size and position, an anchor point, `tap` for touch targets
-- and an optional `step` and `count` for a stack. Fit lays them out the way a ScreenGui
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
}
export type Screen = {
	viewport: Layout.Vec,
	topLeft: Layout.Vec,
	bottomRight: Layout.Vec,
	touch: boolean,
}

local Fit = {}

-- Phone and tablet keep a notch or status bar plus the 58 pt top bar clear; the console
-- keeps a 5% TV title-safe margin plus the top bar.
local function makeScreen(x: number, y: number, inset: Layout.Vec, bottom: number, touch: boolean)
	local far = { X = inset.X, Y = bottom }
	return { viewport = { X = x, Y = y }, topLeft = inset, bottomRight = far, touch = touch }
end
Fit.SCREENS = {
	phone = makeScreen(390, 844, { X = 0, Y = 47 + 58 }, 34, true),
	tablet = makeScreen(1024, 768, { X = 0, Y = 24 + 58 }, 20, true),
	console = makeScreen(1920, 1080, { X = 96, Y = 54 + 58 }, 54, false),
} :: { [string]: Screen }
Fit.ORDER = { "phone", "tablet", "console" }

-- The slot's i-th position in Scale (a stack moves by `step` per item).
local function at(slot: Slot, i: number): (number, number)
	local step: { number } = slot.step or { 0, 0 }
	local k = i - 1
	return slot.pos[1] + step[1] * k, slot.pos[2] + step[2] * k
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
	for _, name in names do
		local slot = slots[name]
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
		end
	end
	return findings
end

-- Findings at phone, tablet and console, in that order.
function Fit.audit(slots: { [string]: Slot }): { string }
	local all = {}
	for _, screenName in Fit.ORDER do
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
