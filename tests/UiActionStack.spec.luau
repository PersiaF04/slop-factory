-- ActionStack view (#1206): the block sorts its tiles into ORDER, lays them out from the rules on
-- each size change, and destroy disconnects what it made.
local FakeUi = require("./FakeUi")
local View = require("../templates/simulator/src/client/ui/ActionStack")
local Rules = require("../templates/simulator/src/shared/ActionStack")
local Theme = require("../templates/simulator/src/shared/Theme")
local Icons = require("../templates/simulator/src/shared/Icons")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")
local Stage = require("../templates/simulator/src/shared/Stage")
local Slots = require("../templates/simulator/src/shared/Slots")

local function rig(scale: number?)
	local rbx = FakeUi.world()
	local log = { unpressed = 0, placed = nil :: any, watch = nil :: any, cut = false }
	local motion = {
		enabled = function()
			return false
		end,
		tween = function() end,
		scale = function() end,
		press = function()
			return function()
				log.unpressed += 1
			end
		end,
	}
	local tile = { rbx = rbx, motion = motion, theme = Theme, icons = Icons, iconArt = IconArt }
	tile.rules, tile.minText, tile.phone = Rules, 14, true
	local stack = View.mount({
		tile = tile :: any,
		parent = rbx.Instance.new("ScreenGui"),
		place = function(f)
			log.placed = f
		end,
		watch = function(_, fn)
			log.watch = fn
			return {
				Disconnect = function()
					log.cut = true
				end,
			}
		end,
		scale = if scale
			then function()
				return scale
			end
			else nil,
	})
	return stack, log, rbx
end

return function(t)
	t.test("tiles sort into Rebirth, Quests, Journey and relay on a resize", function()
		local stack, log, rbx = rig()
		t.expect(log.placed == stack.root and log.watch == stack.layout, "placed and watched")
		local taps = {}
		stack.add("journey", "Journey", function()
			table.insert(taps, "journey")
		end)
		stack.add("rebirth", "Rebirth", function() end)
		stack.add("quests", "Quests", function() end)
		t.expect(stack.tiles[1].name == "rebirth" and stack.tiles[3].name == "journey")
		stack.root.AbsoluteSize = rbx.Vector2.new(146, 250) -- the landscape phone's tall column
		log.watch()
		local top, low = stack.tiles[1].wrap, stack.tiles[2].wrap
		t.expect(math.abs(top.Size.X.Scale - 1) < 1e-6, "Rebirth spans the column") -- 12-27 column
		t.expect(low.Position.Y.Scale > top.Position.Y.Scale, "Quests below it")
		t.expect(math.abs(low.Position.X.Scale - top.Position.X.Scale) < 1e-6, "one column")
		stack.root.AbsoluteSize = rbx.Vector2.new(281, 60) -- turned to landscape
		log.watch()
		t.expect(top.Position.Y.Scale == low.Position.Y.Scale, "one row")
		stack.tiles[3].button.Activated:Fire()
		t.expect(taps[1] == "journey", "a tap reaches its handler")
	end)

	t.test("two tiles share the block when a game has no Journey", function()
		local stack, _, rbx = rig()
		stack.add("rebirth", "Rebirth", function() end)
		stack.add("quests", "Quests", function() end)
		stack.root.AbsoluteSize = rbx.Vector2.new(281, 60)
		stack.layout()
		local a, b = stack.tiles[1].wrap, stack.tiles[2].wrap
		t.expect(math.abs(b.Position.X.Scale + b.Size.X.Scale - 1) < 1e-6, "hugs the right edge")
		t.expect(a.Position.X.Scale < b.Position.X.Scale, "Rebirth first")
	end)

	t.test("at 1080p the tiles hold their 44 pt faces inside their cells (#1562)", function()
		local area = { X = 1920, Y = 1020 } -- a 1080p desktop's safe area
		local s = Stage.scale(area)
		t.expect(s > 2, "the phone layout scaled up")
		local stack, _, rbx = rig(s)
		for _, name in Rules.ORDER do
			stack.add(name, name, function() end)
		end
		local slot = (Slots :: any).actionStack
		local w, h = slot.size[1] * area.X, slot.size[2] * area.Y -- the block in screen px
		stack.root.AbsoluteSize = rbx.Vector2.new(w, h)
		stack.layout()
		for _, tile in stack.tiles do
			local cellH = tile.wrap.Size.Y.Scale * h / s -- the cell in the stage's units
			t.expect(cellH >= Rules.MIN - 1e-6, `{tile.name}: the face's 44 pt floor fits`)
			t.expect(cellH <= Rules.MAX[2] + 1e-6, `{tile.name}: capped`)
			local foot = tile.wrap.Position.Y.Scale + tile.wrap.Size.Y.Scale
			t.expect(foot <= 1 + 1e-6, `{tile.name}: inside the block, clear of Train`)
		end
	end)

	t.test("a tile once only; destroy disconnects and removes the block", function()
		local stack, log = rig()
		stack.add("quests", "Quests", function() end)
		t.expect(not pcall(stack.add, "quests", "Quests", function() end), "no duplicates")
		stack.layout() -- before the first layout: AbsoluteSize unset, nothing moves
		stack.destroy()
		t.expect(log.cut and log.unpressed == 1 and stack.root.destroyed, "cleaned up")
		t.expect(#stack.tiles == 0, "tiles released")
	end)
end
