--!strict
-- Hotbar (#586): up to SIZE quick slots holding inventory uids. The player assigns an item to
-- a slot, selects a slot (number keys or a touch slot) or cycles through the filled ones
-- (gamepad bumpers). Pure model: the client fires the selected uid to the server as an equip
-- intent, and the server checks the player owns it. Written from scratch (idea only).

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

return Hotbar
