-- MenuIcons (#1194): each HUD menu slot wears its own Icons medallion; on a kite diamond the
-- coin sits level inside the sail, on a pill it takes the left gutter the label pads around.
local roblox = require("@lune/roblox")
local IconArt = require("../templates/simulator/src/client/ui/IconArt")
local Icons = require("../templates/simulator/src/shared/Icons")
local MenuIcons = require("../templates/simulator/src/client/ui/MenuIcons")
local Slots = require("../templates/simulator/src/shared/Slots")
local Theme = require("../templates/simulator/src/shared/Theme")

local motion = {
	enabled = function()
		return false
	end,
	scale = function() end,
	tween = function(inst: any, _preset: string, goal: any)
		inst.Rotation = goal.Rotation
	end,
}
local env = {
	rbx = roblox,
	iconArt = IconArt,
	icons = Icons,
	art = { rbx = roblox, motion = motion, theme = Theme },
}

local function button()
	local wrap = roblox.Instance.new("Frame")
	local b = roblox.Instance.new("TextButton")
	b.Parent = wrap
	return wrap, b
end

return function(t)
	t.test("every menu slot maps to a distinct Icons.MENU name", function()
		local seen = {}
		for name, icon in MenuIcons.SLOT do
			t.expect(Slots[name] ~= nil, `{name} is a Slots.luau slot`)
			t.expect(table.find(Icons.MENU, icon) ~= nil, `{name} wears a menu icon`)
			t.expect(not seen[icon], `{icon} is worn once`)
			seen[icon] = true
			t.expect(MenuIcons.key(Slots, Slots[name]) == icon, `{name} looks up {icon}`)
		end
		t.expect(MenuIcons.key(Slots, Slots.bar) == nil, "the currency bar wears none")
	end)

	t.test("on a kite the coin sits level inside the diamond", function()
		local wrap, b = button()
		local kite = roblox.Instance.new("Frame")
		kite.Rotation, kite.Parent = 45, wrap
		kite.Position, kite.Size =
			roblox.UDim2.fromScale(0.5, 0.4), roblox.UDim2.fromScale(0.6, 0.6)
		local icon = MenuIcons.attach(env, { wrap = wrap, button = b, kite = kite, name = "shop" })
		t.expect(icon.frame.Parent == wrap and icon.frame.Rotation == 0, "level, not on the sail")
		t.expect(icon.frame.Position == kite.Position, "centred on the diamond")
		t.expect(
			math.abs(icon.frame.Size.X.Scale - 0.6 * MenuIcons.SAIL) < 1e-5,
			"inside its inscribed circle"
		)
		t.expect(icon.frame.ZIndex > b.ZIndex, "drawn over the button")
		t.expect(b:FindFirstChildOfClass("UIPadding") == nil, "the kite's label keeps its padding")
	end)

	t.test("on a pill the coin takes the gutter and the label pads round it", function()
		local wrap, b = button()
		local icon = MenuIcons.attach(env, { wrap = wrap, button = b, name = "quests" })
		local pad = b:FindFirstChildOfClass("UIPadding") :: any
		t.expect(
			math.abs(pad.PaddingLeft.Scale - MenuIcons.GUTTER) < 1e-5,
			"label clears the gutter"
		)
		t.expect(
			math.abs(icon.frame.Position.X.Scale - MenuIcons.GUTTER / 2) < 1e-5,
			"coin centred in it"
		)
		t.expect(icon.frame:FindFirstChild("Chit"), "the quests gift medallion")
	end)

	t.test("with no wrap the coin sits inside the button, mapped back into the gutter", function()
		local _, b = button()
		local icon = MenuIcons.attach(env, { button = b, name = "back" })
		local g = MenuIcons.GUTTER
		t.expect(icon.frame.Parent == b, "inside the bare button")
		-- In padded space: the gutter's centre sits g/2 left of the padded edge, as a share of 1 - g.
		local x = icon.frame.Position.X.Scale * (1 - g) + g
		t.expect(math.abs(x - g / 2) < 1e-5, "back in the gutter's centre")
	end)
end
