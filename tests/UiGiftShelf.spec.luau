-- UiGiftShelf (#1564): 4x3 playtime gift shelf inside the Daily card.
local Config = require("../games/kite-rush/Config")
local GiftShelf = require("../templates/simulator/src/client/ui/GiftShelf")
local RetentionGoals = require("../templates/simulator/src/shared/RetentionGoals")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any

return function(t)
	t.test("GiftShelf renders 12 playtime gifts and fires claim only on ready slots", function()
		local claimed, handlers: { [any]: () -> () } = {}, {}
		local now = 1000 + 5 * 60
		local shelf = GiftShelf.new({ rbx = roblox }, {
			logic = RetentionGoals,
			theme = Theme,
			config = Config,
			abbreviate = Rules.abbreviate,
			now = function()
				return now
			end,
			tap = function(btn, fn)
				handlers[btn.Name] = fn
			end,
			claim = function(slot)
				table.insert(claimed, slot)
			end,
		})
		shelf.sync({ started = 1000, claimed = { 1 } })
		local grid = shelf.root:FindFirstChild("Grid")
		t.expect(grid:FindFirstChild("Gift1") ~= nil and grid:FindFirstChild("Gift12") ~= nil)
		handlers.Gift1()
		handlers.Gift2()
		handlers.Gift2()
		handlers.Gift4()
		t.expect(#claimed == 1 and claimed[1] == 2, "only slot 2 fires once")
	end)
end
