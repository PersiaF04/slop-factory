--!strict
-- Hotbar (#586): up to SIZE quick slots holding inventory uids. The player assigns an item to
-- a slot, selects a slot (number keys or a touch slot) or cycles through the filled ones
-- (gamepad bumpers). Pure model: the client fires the selected uid to the server as an equip
-- intent, and the server checks the player owns it. Written from scratch (idea only).
-- `mount` draws the slots along the bottom of the safe area and binds them through
-- device/Actions: keys 1-6 pick a slot, gamepad bumpers (or the touch button) cycle.

local Actions = require("./device/Actions")

export type Bar = { size: number, slots: { [number]: string }, selected: number? }

local Hotbar = {}

Hotbar.SIZE = 6

function Hotbar.new(size: number?): Bar
	local n = size or Hotbar.SIZE
	assert(n >= 1 and n <= Hotbar.SIZE, `a hotbar holds 1 to {Hotbar.SIZE} slots`)
	return { size = n, slots = {}, selected = nil }
end

local function inRange(bar: Bar, slot: number): boolean
	return slot >= 1 and slot <= bar.size and slot % 1 == 0
end

-- Puts `uid` in `slot` (nil empties it). An item lives in one slot only, so assigning it
-- again moves it. Returns false for a slot outside the bar.
function Hotbar.assign(bar: Bar, slot: number, uid: string?): boolean
	if not inRange(bar, slot) then
		return false
	end
	if uid then
		for other, held in bar.slots do
			if held == uid then
				bar.slots[other] = nil
				if bar.selected == other and other ~= slot then
					bar.selected = slot
				end
			end
		end
	end
	if uid then
		bar.slots[slot] = uid
	else
		bar.slots[slot] = nil
		if bar.selected == slot then
			bar.selected = nil
		end
	end
	return true
end

-- Selects a filled slot and returns its uid; an empty or unknown slot changes nothing.
function Hotbar.select(bar: Bar, slot: number): string?
	if not inRange(bar, slot) or bar.slots[slot] == nil then
		return nil
	end
	bar.selected = slot
	return bar.slots[slot]
end

-- Moves the selection `step` (+1 or -1) to the next filled slot, wrapping around and
-- skipping empty ones. Returns the newly selected uid, or nil when the bar is empty.
function Hotbar.cycle(bar: Bar, step: number): string?
	local dir = if step < 0 then -1 else 1
	local from = bar.selected or (if dir == 1 then 0 else bar.size + 1)
	for i = 1, bar.size do
		local slot = (from - 1 + dir * i) % bar.size + 1
		if bar.slots[slot] ~= nil then
			bar.selected = slot
			return bar.slots[slot]
		end
	end
	return nil
end

-- The selected uid, or nil.
function Hotbar.current(bar: Bar): string?
	return if bar.selected then bar.slots[bar.selected] else nil
end

-- Empties every slot whose item is no longer in `owned` (uid -> anything), e.g. after a
-- sale or a trade. Returns true when a slot changed.
function Hotbar.prune(bar: Bar, owned: { [string]: any }): boolean
	local changed = false
	for slot, uid in bar.slots do
		if owned[uid] == nil then
			Hotbar.assign(bar, slot, nil)
			changed = true
		end
	end
	return changed
end

Hotbar.STRINGS = { title = "Slots" }
Hotbar.KEYS = { "One", "Two", "Three", "Four", "Five", "Six" }
Hotbar.MIN_SLOT = 64 -- touch slot size floor in pixels

-- Roblox globals go through .ui so specs mount fake Instances (as LeaderboardPanel does).
Hotbar.ui = {
	scale = function(x: number, y: number)
		return (UDim2 :: any).fromScale(x, y)
	end,
	vec = function(x: number, y: number)
		return (Vector2 :: any).new(x, y)
	end,
	enum = function(set: string, name: string)
		return (Enum :: any)[set][name]
	end,
	make = function(className: string, props: { [string]: any }, parent: any): any
		local node = (Instance :: any).new(className)
		for key, value in props do
			node[key] = value
		end
		node.Parent = parent
		return node
	end,
}

export type Host = {
	gui: any, -- a ScreenGui; the bar keeps to its safe insets
	cas: any?, -- ContextActionService (or a fake); no bindings without it
	label: (uid: string) -> string, -- the slot text for an item
	onSelect: (uid: string) -> (), -- fire the equip intent here
}

-- Mounts the bar under host.gui. Returns the slot buttons and `refresh`, to call after
-- assign or prune so the slots show the bar again.
function Hotbar.mount(bar: Bar, host: Host): { root: any, buttons: { any }, refresh: () -> () }
	local ui = Hotbar.ui
	host.gui.ScreenInsets = ui.enum("ScreenInsets", "CoreUISafeInsets")
	local root = ui.make("Frame", {
		Name = "Hotbar",
		AnchorPoint = ui.vec(0.5, 1),
		Position = ui.scale(0.5, 0.99),
		Size = ui.scale(0.11 * bar.size, 0.1),
		BackgroundTransparency = 1,
	}, host.gui)
	ui.make("UIListLayout", { FillDirection = ui.enum("FillDirection", "Horizontal") }, root)
	local buttons: { any } = {}
	local function refresh()
		for slot, button in buttons do
			local uid = bar.slots[slot]
			button.Text = if uid then host.label(uid) else ""
			button.BackgroundTransparency = if bar.selected == slot then 0 else 0.5
		end
	end
	local function picked(uid: string?)
		if uid then
			host.onSelect(uid)
		end
		refresh()
	end
	for slot = 1, bar.size do
		local button = ui.make("TextButton", {
			Name = `Slot{slot}`,
			Size = ui.scale(1 / bar.size, 1),
			TextScaled = true,
		}, root)
		ui.make("UISizeConstraint", { MinSize = ui.vec(Hotbar.MIN_SLOT, Hotbar.MIN_SLOT) }, button)
		ui.make("UITextSizeConstraint", { MinTextSize = 14 }, button)
		button.Activated:Connect(function()
			picked(Hotbar.select(bar, slot))
		end)
		buttons[slot] = button
	end
	if host.cas then
		local keys, pads = {}, { ui.enum("KeyCode", "ButtonR1"), ui.enum("KeyCode", "ButtonL1") }
		for slot = 1, bar.size do
			keys[slot] = ui.enum("KeyCode", Hotbar.KEYS[slot])
		end
		Actions.bind(host.cas, "Hotbar", {
			title = Hotbar.STRINGS.title,
			keyboard = keys,
			gamepad = pads,
		}, function(state, input)
			if state ~= ui.enum("UserInputState", "Begin") then
				return
			end
			local key = input and input.KeyCode
			local slot = table.find(keys, key)
			if slot then
				picked(Hotbar.select(bar, slot))
			else -- a bumper, or the touch button
				picked(Hotbar.cycle(bar, if key == pads[2] then -1 else 1))
			end
		end)
	end
	refresh()
	return { root = root, buttons = buttons, refresh = refresh }
end

return Hotbar
