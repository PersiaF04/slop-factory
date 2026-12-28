-- The placement tray (#1611 redesign): a row of equipped critter cards over a pad —
-- a tile tap picks and reports through onPick; show/hide gate the surface.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")

return function(t)
	local CARDS = {
		{ uid = "u1", name = "Gale Moth", level = 2, cost = "40" },
		{ uid = "u2", name = "Thunder Ray", level = 1, cost = "160" },
		{ uid = "u3", name = "Puff Sprite", level = 4, cost = "40" },
		{ uid = "u4", name = "Leaf Glider", level = 1, cost = "40" },
		{ uid = "u5", name = "Spare", level = 1, cost = "40" },
	}
	t.test("the row builds, a tile tap picks and reports, hide closes", function()
		local layer = roblox.Instance.new("Frame")
		local taps = {}
		local tray = require("../templates/simulator/src/client/ui/DefenceTray").mount({
			rbx = roblox,
			Theme = Theme,
			tokens = Theme.base,
			phone = true,
			Fit = { apply = function() end },
			slot = {},
			layer = layer,
			text = Defence.TEXT.tray,
			tap = function(button, fn)
				taps[button] = fn
			end,
		} :: any)
		t.expect(not (layer :: any).DefenceTray.Visible, "hidden until a pad opens it")
		local picked
		tray.onPick = function(uid, i)
			picked = `{uid}@{i}`
		end
		tray.show(CARDS)
		t.expect((layer :: any).DefenceTray.Visible and tray.isOpen(), "show() opens the row")
		t.expect(
			not (layer :: any).DefenceTray:FindFirstChild("Card5", true),
			"the row caps at four"
		)
		t.expect(#tray.buttons == 4, "four tiles built")
		taps[tray.buttons[2]]()
		t.expect(picked == "u2@2" and tray.index == 2, picked)
		tray.hide()
		t.expect(not tray.isOpen(), "hide closes the tray")
		-- Every label keeps the 14 pt floor.
		for _, g in (layer :: any):GetDescendants() do
			if g:IsA("TextLabel") then
				t.expect(g.TextSize >= 14 and not g.TextScaled, "text never under 14")
			end
		end
	end)
end
