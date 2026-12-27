-- Kite Dive's paper nodes (#1167): Theme-token fills with a rounded ink outline, and text at
-- the label role's fixed size (14 on phones, never TextScaled) in a colour that reads on it.
local DivePaper = require("../templates/simulator/src/client/ui/DivePaper")
local FakeUi = require("./FakeUi")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox")

return function(t)
	t.test("surfaces get a token fill and an ink outline; text reads on them", function()
		local rbx, made, instance = FakeUi.world()
		local phone, parent = true, instance("Frame")
		local deps = {
			rbx = rbx,
			Theme = Theme,
			phone = function()
				return phone
			end,
		}
		local button = DivePaper.make(deps, "TextButton", parent, "accent")
		t.expect(
			button.Parent == parent
				and button.BackgroundColor3 == roblox.Color3.fromHex(Theme.base.accent)
		)
		local stroke = FakeUi.all(made, "UIStroke")[1]
		t.expect(
			stroke.Parent == button and stroke.Color == roblox.Color3.fromHex(Theme.base.ink),
			"inked"
		)
		t.expect(FakeUi.all(made, "UICorner")[1].Parent == button, "rounded")
		local on = Theme.textOn(Theme.base, "accent")
		t.expect(button.TextColor3 == roblox.Color3.fromHex(on), "text that reads on it")
		t.expect(button.TextSize == 14 and not button.TextScaled, "the phone's label size")
		phone = false
		local label = DivePaper.make(deps, "TextLabel", parent)
		t.expect(label.TextSize == Theme.size("label", false) and label.BackgroundTransparency == 1)
		t.expect(#FakeUi.all(made, "UIStroke") == 1, "a bare label has no outline")
	end)
end
