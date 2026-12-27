-- WelcomeParts (#1187): the welcome-back card's paper pieces under the Lune roblox fake —
-- token colours, fixed phone type sizes, the hidden tipped seal and a 44 pt claim tab.
local roblox = require("@lune/roblox")
local Parts = require("../templates/simulator/src/client/ui/WelcomeParts")
local Theme = require("../templates/simulator/src/shared/Theme")

local function hex(c: any): string
	return string.format("#%02x%02x%02x", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end

return function(t)
	local P = Parts.new({ rbx = roblox, theme = Theme, phone = true })
	local host = roblox.Instance.new("Frame")

	t.test("text is fixed-size token type; chalk display type gets the ink outline", function()
		local body = P.text(host, "body", Theme.textOn(Theme.base, "paper"), 1)
		t.expect(not body.TextScaled and body.TextSize == Theme.size("body", true))
		t.expect(body.TextSize >= 14 and body:FindFirstChildOfClass("UIStroke") == nil)
		local display = P.text(host, "heading", Theme.base.chalk, 2)
		t.expect(display:FindFirstChildOfClass("UIStroke") ~= nil)
	end)

	t.test("the seal is premium gold, tipped, hidden until slammed on", function()
		local seal, label = P.stamp(host)
		t.expect(not seal.Visible and seal.Rotation == Parts.TILT)
		t.expect(hex(seal.BackgroundColor3) == Theme.base.premium, hex(seal.BackgroundColor3))
		t.expect(label.Parent == seal and label.TextSize == Theme.size("heading", true))
	end)

	t.test("the claim tab is buy green with a 44 pt minimum", function()
		local button = P.button(host, 5)
		t.expect(button:IsA("TextButton") and button.LayoutOrder == 5)
		t.expect(hex(button.BackgroundColor3) == Theme.base.buy)
		local min = button:FindFirstChildOfClass("UISizeConstraint").MinSize
		t.expect(min.X >= 44 and min.Y >= 44)
	end)
end
