-- The placement tray (#1611 redesign): a row of equipped critter cards over a pad —
-- a tile tap picks and reports through onPick; show/hide gate the surface. Touch gets
-- ✕/✓ chips; keyboard index keys and gamepad bumpers move the same selection.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")

return function(t)
	local function mount(touch: boolean)
		local layer = roblox.Instance.new("Frame")
		local taps = {}
		local tray = require("../templates/simulator/src/client/ui/DefenceTray").mount({
			rbx = roblox,
			Theme = Theme,
			tokens = Theme.base,
			phone = true,
			touch = touch,
			Fit = { apply = function() end },
			slot = {},
			layer = layer,
			text = Defence.TEXT.tray,
			tap = function(button, fn)
				taps[button] = fn
			end,
		} :: any)
		return tray, layer, taps
	end
	local CARDS = {
		{ uid = "u1", name = "Gale Moth", level = 2, cost = "40" },
		{ uid = "u2", name = "Thunder Ray", level = 1, cost = "160" },
		{ uid = "u3", name = "Puff Sprite", level = 4, cost = "40" },
		{ uid = "u4", name = "Leaf Glider", level = 1, cost = "40" },
		{ uid = "u5", name = "Spare", level = 1, cost = "40" },
	}
	t.test("the row builds, a tile tap picks and reports, hide closes", function()
		local tray, layer, taps = mount(true)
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
	t.test("keys and bumpers move the pick; chips gate on touch", function()
		local tray, layer = mount(true)
		tray.show(CARDS)
		t.expect(tray.selected() == "u1", "the first card is picked by default")
		tray.index_(3)
		t.expect(tray.selected() == "u3", "key 3 selects the third card")
		tray.cycle(-1)
		t.expect(tray.selected() == "u2", "bumpers step back one")
		tray.cycle(2)
		t.expect(tray.selected() == "u4", "bumpers step two forward")
		tray.cycle(1)
		t.expect(tray.selected() == "u1", "bumpers wrap to the first card")
		t.expect(
			(layer :: any).DefenceTray:FindFirstChild("Place", true).Visible
				and (layer :: any).DefenceTray:FindFirstChild("Cancel", true).Visible,
			"chips show on touch"
		)
		local tray2, layer2 = mount(false)
		tray2.show(CARDS)
		t.expect(
			not (layer2 :: any).DefenceTray:FindFirstChild("Place", true).Visible,
			"chips stay hidden without touch"
		)
	end)
end
