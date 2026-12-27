--!strict
-- ActionStack view (#1206): the right-hand action stack's block at Slots.actionStack, holding
-- Rebirth, Quests and Journey as ActionTiles in shared/ActionStack.ORDER. The block lays its
-- tiles out from shared/ActionStack.cells: a row where it is wide, two columns with Rebirth on
-- top on a portrait phone. It relays only when its AbsoluteSize changes (a rotation or a
-- resize), never per frame, and `destroy` disconnects everything it made.
--
--   local stack = require(script.ui.ActionStack).mount({ tile = tileDeps, parent = gui,
--   	place = function(f) Fit.apply(f, Slots.actionStack) end,
--   	watch = function(f, fn) return f:GetPropertyChangedSignal("AbsoluteSize"):Connect(fn) end })
--   local quests = stack.add("quests", Rules.HUD_TEXT.quests, openQuests); quests.dot(2)

local ActionTile = require("./ActionTile")

local ActionStack = {}

export type Options = {
	tile: ActionTile.Deps, -- rbx, motion, theme, icons, iconArt, rules, minText, phone
	parent: any,
	place: (any) -> (), -- Fit.apply at Slots.actionStack
	watch: ((any, () -> ()) -> any)?, -- AbsoluteSize changes -> a connection
	scale: (() -> number)?, -- the HUD's UIScale (shared/Stage), 1 when unset
}

function ActionStack.mount(o: Options)
	local r, rules = o.tile.rbx, o.tile.rules
	local UDim2 = r.UDim2
	local block = r.Instance.new("Frame")
	block.Name, block.BackgroundTransparency = "ActionStack", 1
	o.place(block)
	block.Parent = o.parent
	local tiles: { any } = {}
	local stack = { root = block, tiles = tiles }

	-- Place the tiles in the block's current size, as Scale rects. AbsoluteSize is in screen px,
	-- after the Stage's UIScale; the rules run in the stage's own units, where the faces' 44 pt
	-- floor lives, so the 76 px cap and the floor agree at 1080p and up (Devin, #1562).
	function stack.layout()
		local size, s = block.AbsoluteSize, if o.scale then math.max(o.scale(), 1e-3) else 1
		local w, h = size and size.X / s or 0, size and size.Y / s or 0
		if w <= 0 or h <= 0 then
			return -- not laid out yet: the size watch calls again
		end
		local cells = rules.cells(w, h, o.tile.minText, #tiles)
		for i, tile in tiles do
			local c = cells[i]
			tile.wrap.Position = UDim2.fromScale(c.x / w, c.y / h) -- device-check: ignore (in the slot)
			tile.wrap.Size = UDim2.fromScale(c.width / w, c.height / h)
		end
	end

	function stack.add(name: string, text: string, onTap: () -> ()): any
		for _, tile in tiles do
			assert(tile.name ~= name, `ActionStack: {name} added twice`)
		end
		local tile = ActionTile.new(o.tile, name, text, onTap)
		tile.wrap.Parent = block
		table.insert(tiles, tile)
		table.sort(tiles, function(a, b)
			return a.order < b.order
		end)
		stack.layout()
		return tile
	end

	local watching = o.watch and o.watch(block, stack.layout)
	function stack.destroy()
		if watching then
			watching:Disconnect()
			watching = nil
		end
		for _, tile in tiles do
			tile.unpress()
		end
		table.clear(tiles)
		block:Destroy()
	end

	return stack
end

return table.freeze(ActionStack)
