--!strict
-- PadNav (#1195): gamepad and console navigation's pure rules. An opened menu card takes the
-- selection on its first button in reading order (Close last), the selection cannot leave the
-- card, B closes it, and the selection goes back to the HUD button that opened it. The prompt
-- strip (A Select, B Back) shows only while UserInputService.PreferredInput is Gamepad.
-- client/ui/PadNav applies these; server/PadTaps logs them. Nothing here grants anything.

local PadNav = {}

-- Player-facing words, from this string table (LocalizationService picks them up).
PadNav.TEXT = table.freeze({ select = "Select", back = "Back" })
-- The prompt strip, in reading order: a gamepad KeyCode name and the TEXT key it names.
PadNav.PROMPTS = table.freeze({
	table.freeze({ key = "ButtonA", text = "select" }),
	table.freeze({ key = "ButtonB", text = "back" }),
})
-- B closes the open card; Backspace does on a keyboard (device/Actions needs both).
PadNav.BACK = table.freeze({ pad = "ButtonB", key = "Backspace" })
-- The selection ring: an ink outline `outset` px outside the button, drawn at `thick` px, that
-- pops from `pop` px each time the selection moves (reduced motion draws it straight at `thick`).
PadNav.RING = table.freeze({ outset = 4, thick = 4, pop = 7 })
-- What server/PadTaps logs: a card opened under the gamepad, and one closed with B.
PadNav.EVENTS = table.freeze({ "open", "back" })

export type Box = { x: number, y: number, close: boolean? }

-- True when prompts and auto-selection follow the gamepad: PreferredInput's name is "Gamepad".
function PadNav.pad(preferred: string): boolean
	return preferred == "Gamepad"
end

-- The one open card's name, or nil. Panels keeps at most one open; a stray second one resolves
-- to the first name alphabetically, so B always closes the same card.
function PadNav.open(shown: { [string]: boolean }): string?
	local pick: string? = nil
	for name, on in shown do
		if on and (pick == nil or name < pick) then
			pick = name
		end
	end
	return pick
end

-- The index of the button an opened card selects first: the top row, then the leftmost, with
-- Close only when nothing else can take it. Rows within ROW px of each other count as one. nil
-- for no buttons.
PadNav.ROW = 8
function PadNav.entry(boxes: { Box }): number?
	local best: number? = nil
	for i, b in boxes do
		local cur = if best then boxes[best] else nil
		if cur == nil then
			best = i
		elseif (cur.close or false) ~= (b.close or false) then
			best = if cur.close then i else best
		elseif math.abs(b.y - cur.y) > PadNav.ROW then
			best = if b.y < cur.y then i else best
		elseif b.x < cur.x then
			best = i
		end
	end
	return best
end

-- Where the selection goes when a card closes: back to `before` (the HUD button selected when it
-- opened) while that is still on screen, else nowhere (nil), so it never sits on a hidden card.
function PadNav.restore<T>(before: T?, shown: boolean): T?
	return if before ~= nil and shown then before else nil
end

-- The ring's stroke when the selection lands: (from, to) px.
function PadNav.ring(reduced: boolean): (number, number)
	return if reduced then PadNav.RING.thick else PadNav.RING.pop, PadNav.RING.thick
end

return table.freeze(PadNav)
