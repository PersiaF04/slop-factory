-- PerkTip (#1179): the perk tree's tooltip under the Lune roblox fake. It names the perk, its
-- level and effect; its button reads what a tap will do and only asks the server when the
-- player can pay.
local roblox = require("@lune/roblox")
local Config = require("../games/kite-rush/Config")
local PerkTip = require("../templates/simulator/src/client/ui/PerkTip")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Theme = require("../templates/simulator/src/shared/Theme")

local function rig()
	local asked, tap = {}, nil
	local tip = PerkTip.new({
		rbx = roblox,
		theme = Theme,
		phone = true,
		motion = {
			press = function()
				return function() end
			end,
		},
		onTap = function(_, fn)
			tap = fn
			return function()
				tap = nil
			end
		end,
		ask = function(id)
			table.insert(asked, id)
		end,
	})
	return tip, asked, function()
		tap()
	end
end

return function(t)
	t.test("the tooltip names the perk and its button asks only when the player can pay", function()
		local tip, asked, tap = rig()
		local tailwind = PerkTree.node(Config, "tailwind")
		local data = { perkTree = { gust = 1 } }
		tip.show(tailwind, PerkTree.detail(Config, data, tailwind, 5))
		t.expect(tip.frame.Title.Text == "Tailwind", tip.frame.Title.Text)
		t.expect(tip.frame.Effect.Text == "0/5  +10% training", tip.frame.Effect.Text)
		t.expect(tip.frame.Buy.Text == "Need 25 more Gems" and not tip.frame.Buy.Active)
		t.expect(tip.frame.Buy.TextSize >= 14 and not tip.frame.Buy.TextScaled, "14 on phones")
		tap()
		t.expect(#asked == 0, "no ask the server would refuse")
		tip.show(tailwind, PerkTree.detail(Config, data, tailwind, 30))
		t.expect(tip.frame.Buy.Text == "Upgrade: 30 Gems" and tip.frame.Buy.Active)
		t.expect("#" .. tip.frame.Buy.BackgroundColor3:ToHex():lower() == Theme.base.buy)
		tap()
		t.expect(asked[1] == "tailwind", "the tap names the perk, not a result")
	end)
end
