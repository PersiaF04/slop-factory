-- The placement tray (#1611 redesign): a row of equipped critter cards over a pad —
-- a tile tap picks and reports through onPick; show/hide gate the surface. Touch gets
-- ✕/✓ chips; keyboard index keys and gamepad bumpers move the same selection.
local roblox = require("@lune/roblox")
local Theme = require("../templates/simulator/src/shared/Theme")
local Defence = require("../templates/simulator/src/shared/Defence")

return function(t)
	local function mount(touch: boolean)
		local layer = roblox.Instance.new("Frame")
		local taps, equipped = {}, 0
		local tray = require("../templates/simulator/src/client/ui/DefenceTray").mount({
			rbx = roblox,
			Theme = Theme,
			tokens = Theme.base,
			phone = true,
			touch = touch,
			Fit = { apply = function() end },
			slot = {},
			layer = layer,
			icon = function(speciesId: string): any
				local f = roblox.Instance.new("Frame")
				roblox.Instance.new("Frame").Parent = f
				f:FindFirstChildOfClass("Frame").Name = `Art_{speciesId}` -- the species mark inside
				return f
			end,
			text = Defence.TEXT.tray,
			tap = function(button, fn)
				taps[button] = fn
				taps[button.Name] = fn -- FindFirstChild hands back a fresh userdata in Lune
			end,
			equip = function()
				equipped += 1
			end,
		} :: any)
		return tray, layer, taps, function()
			return equipped
		end
	end
	local CARDS = {
		{ uid = "u1", id = "gale_moth", name = "Gale Moth", level = 2, cost = "40" },
		{ uid = "u2", id = "thunder_ray", name = "Thunder Ray", level = 1, cost = "160" },
		{ uid = "u3", id = "puff_sprite", name = "Puff Sprite", level = 4, cost = "40" },
		{ uid = "u4", id = "leaf_glider", name = "Leaf Glider", level = 1, cost = "40" },
		{ uid = "u5", id = "spare", name = "Spare", level = 1, cost = "40" },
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
		-- Each card draws its species icon over the level-and-cost line (#1893).
		local card2 = tray.buttons[2]
		t.expect(
			(card2:FindFirstChild("Icon", true) :: any) ~= nil
				and (card2:FindFirstChild("Art_thunder_ray", true) :: any) ~= nil
				and (card2:FindFirstChild("Line", true) :: any).Text == "Lv 1 · 160",
			"a card is its species icon over the cost"
		)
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
		local cancel = (layer :: any).DefenceTray:FindFirstChild("Cancel", true)
		t.expect(
			(layer :: any).DefenceTray:FindFirstChild("Place", true).Visible
				and cancel.Visible
				and cancel.Text == "Cancel", -- a word, not "✕" — the glyph isn't in the font
			"chips show on touch"
		)
		local tray2, layer2 = mount(false)
		tray2.show(CARDS)
		t.expect(
			not (layer2 :: any).DefenceTray:FindFirstChild("Place", true).Visible,
			"chips stay hidden without touch"
		)
	end)
	t.test("an empty inventory names the empty state and offers Equip critters", function()
		local tray, layer, taps, equipped = mount(true)
		tray.show({})
		t.expect(
			(layer :: any).DefenceTray:FindFirstChild("Empty", true) ~= nil
				and (layer :: any).DefenceTray:FindFirstChild("Empty", true).Text
					== "No critters equipped",
			"the row says why it's empty"
		)
		t.expect(
			not (layer :: any).DefenceTray:FindFirstChild("Place", true).Visible
				and (layer :: any).DefenceTray:FindFirstChild("Cancel", true).Visible,
			"no Place on an empty row; Cancel still bails"
		)
		local equip = (layer :: any).DefenceTray:FindFirstChild("Equip", true)
		t.expect(
			equip ~= nil and equip.Text == "Equip critters",
			"the empty row offers the Critters panel"
		)
		taps.Equip()
		t.expect(equipped() == 1, "the tap fires d.equip")
		tray.show(CARDS)
		t.expect(
			(layer :: any).DefenceTray:FindFirstChild("Empty", true) == nil
				and (layer :: any).DefenceTray:FindFirstChild("Equip", true) == nil
				and (layer :: any).DefenceTray:FindFirstChild("Place", true).Visible,
			"restock clears the empty state and restores Place"
		)
	end)
end
