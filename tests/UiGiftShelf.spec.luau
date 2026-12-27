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

	t.test("each gift is a card: the amount big, its name small, a bar toward ready", function()
		local shelf = GiftShelf.new({ rbx = roblox }, {
			logic = RetentionGoals,
			theme = Theme,
			config = Config,
			abbreviate = Rules.abbreviate,
			now = function()
				return 1000 + 5 * 60
			end,
			tap = function() end,
			claim = function() end,
		})
		shelf.sync({ started = 1000, claimed = { 1 } })
		local grid = shelf.root.Grid
		local one, two, four = grid.Gift1, grid.Gift2, grid.Gift4
		t.expect(one.Big.Text == "+100" and one.Small.Text == "Trains", "amount and name")
		t.expect(one.Foot.Text == "Claimed" and not one.Track.Visible, "claimed: no bar")
		t.expect(two.Foot.Text == "Claim" and two.Track.Fill.Size.X.Scale == 1, "ready: full bar")
		local fill = four.Track.Fill.Size.X.Scale -- 5 of 7 minutes played
		t.expect(
			math.abs(fill - 5 / 7) < 1e-6 and string.find(four.Foot.Text, "7m"),
			"counting down"
		)
		t.expect(two.Text == "" and two.Big.TextSize >= 14 and two.Small.TextSize >= 14, "readable")
	end)

	t.test("reward parts split every playtime reward kind", function()
		local function parts(reward)
			return table.concat({ RetentionGoals.rewardParts(reward, Rules.abbreviate) }, "|")
		end
		t.expect(parts({ currency = "Gems", amount = 3 }) == "+3|Gems")
		t.expect(parts({ boost = "luck", minutes = 10 }) == "2x|Luck 10 min")
		t.expect(parts({ spin = 1 }) == "+1|Spin" and parts({ spin = 2 }) == "+2|Spins")
		t.expect(parts({ pet = "giftwrap_gecko" }) == "Exclusive!|Critter")
	end)
end
