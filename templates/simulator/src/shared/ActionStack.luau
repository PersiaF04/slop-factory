--!strict
-- ActionStack (#1206): the right-hand action stack's pure rules. Rebirth, Quests and Journey are
-- one block of equal paper tiles at Slots.actionStack, right of the world centre and above Train.
-- The tiles sit in a row where the block is wide (landscape phone, tablet, desktop, console) and
-- wrap to two columns on a narrow portrait phone, with Rebirth across the top. Every tile is at
-- least 44 pt and wide enough for its label, and capped so it never turns chunky. Also here: the
-- notification dots (a count or "!") and Rebirth's progress toward its glow. Display only: the
-- server decides every rebirth and claim.
--
--   local cells = ActionStack.cells(block.AbsoluteSize.X, block.AbsoluteSize.Y, minText)
--   ActionStack.dot(3) --> "3";  ActionStack.dot(true) --> "!";  ActionStack.dot(0) --> nil
--   local ready, fill = ActionStack.rebirth(cost, balance)

local ActionStack = {}

ActionStack.ORDER = table.freeze({ "friends", "rebirth", "quests", "journey" })
-- The block in the safe area (device/Fit's slot shape): hung from its bottom-right corner just
-- above Train, its top under the goal line, its left edge on the world centre's right edge.
ActionStack.SLOT = table.freeze({
	size = table.freeze({ 0.17, 0.625 }), -- four 44 pt tiles in a column on a landscape phone
	pos = table.freeze({ 0.985, 0.712 }), -- its foot above the touch jump button, phone and tablet
	anchor = table.freeze({ 1, 1 }),
})
-- The world centre the stack keeps off on phones, in safe-area Scale: x0, y0, x1, y1.
ActionStack.CENTRE = table.freeze({ 0.375, 0.3, 0.625, 0.75 })
ActionStack.MIN = 44 -- pt: Layers.MIN_TOUCH
ActionStack.MAX = table.freeze({ 180, 76 }) -- a tile's largest width and height, px
ActionStack.GAP = 6 -- px between tiles
ActionStack.CHARS = 7 -- the longest label in characters ("Rebirth", "Journey")
ActionStack.GLYPH, ActionStack.PAD = 0.6, 4 -- device/Fit's text metrics
ActionStack.DOT_CAP = 9 -- a dot reads "9+" past this

export type Cell = { x: number, y: number, width: number, height: number }

-- The smallest tile width that holds a label at `minText`.
function ActionStack.minWidth(minText: number): number
	local G, P = ActionStack.GLYPH, ActionStack.PAD
	return math.max(ActionStack.MIN, ActionStack.CHARS * G * minText + 2 * P)
end

local function grid(w: number, h: number, cols: number, n: number): (number, number, number)
	local rows = math.ceil(n / cols)
	local gap = ActionStack.GAP
	return (w - (cols - 1) * gap) / cols, (h - (rows - 1) * gap) / rows, rows
end

-- The tiles' rects inside a w x h px block, in ORDER: as many columns as keep every tile wide
-- enough, right- and bottom-aligned so the stack hugs the screen edge and Train. A short first
-- row (Rebirth alone, when three wrap to two columns) spans the full width. `ok` is false when
-- even one column cannot hold 44 pt tiles.
function ActionStack.cells(w: number, h: number, minText: number, n: number?): ({ Cell }, boolean)
	local count = n or #ActionStack.ORDER
	local minW, gap = ActionStack.minWidth(minText), ActionStack.GAP
	local cols = if h >= w * 0.7 then 1 else count -- a tall block is one column
	local tw, th, rows = grid(w, h, cols, count)
	while cols > 1 and (tw < minW or th < ActionStack.MIN) do
		cols -= 1
		tw, th, rows = grid(w, h, cols, count)
	end
	local ok = tw >= minW and th >= ActionStack.MIN
	tw, th = math.min(tw, ActionStack.MAX[1]), math.min(th, ActionStack.MAX[2])
	local lead = count - (rows - 1) * cols -- tiles in the first row
	local span = tw * cols + gap * (cols - 1) -- a full row's width
	local out: { Cell } = {}
	for i = 1, count do
		local row, col, inRow = 1, i, lead
		if i > lead then
			local k = i - lead - 1
			row, col, inRow = 2 + k // cols, k % cols + 1, cols
		end
		local width = if inRow < cols then (span - gap * (inRow - 1)) / inRow else tw
		local x = w - span + (col - 1) * (width + gap)
		local y = h - (rows - row + 1) * th - (rows - row) * gap
		out[i] = { x = x, y = y, width = width, height = th }
	end
	return out, ok
end

-- A notification dot's text: a count (capped "9+"), "!" for a yes/no flag, nil for none.
function ActionStack.dot(value: number | boolean | nil): string?
	if value == true then
		return "!"
	elseif type(value) == "number" and value >= 1 then
		local whole = math.floor(value)
		return if whole > ActionStack.DOT_CAP then `{ActionStack.DOT_CAP}+` else tostring(whole)
	end
	return nil
end

-- Rebirth's tile: ready (the glow) once the balance covers the cost, and the 0..1 fill toward it.
function ActionStack.rebirth(cost: number, balance: number): (boolean, number)
	if cost <= 0 then
		return true, 1
	end
	local fill = math.clamp(balance / cost, 0, 1)
	return fill >= 1, fill
end

return table.freeze(ActionStack)
