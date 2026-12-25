-- Ui (#778): the shared themed primitives build the promised look.
local roblox = require("@lune/roblox")
local Theme = require("../packages/framework/src/Theme")
local Ui = require("../packages/framework/src/Ui")

return function(t)
	local env =
		{ rbx = roblox, theme = Theme.fromSpec({ primary = "#4dabf7", accent = "#ffd43b" }) }

	t.test("buttons are chunky: corner, gradient, stroke, shadow and a press scale", function()
		local wrap, b = Ui.button(env, { text = "Train" })
		local shadow = wrap:FindFirstChildOfClass("Frame")
		t.expect(shadow ~= nil, "a darker shadow frame under the button")
		t.expect(b:FindFirstChildOfClass("UICorner") ~= nil, "rounded")
		t.expect(b:FindFirstChildOfClass("UIGradient") ~= nil, "lighter top")
		local stroke = b:FindFirstChildOfClass("UIStroke")
		t.expect(stroke and stroke.Thickness == env.theme.stroke, "3 px dark stroke")
		t.expect(b:FindFirstChildOfClass("UIScale") ~= nil, "press/hover scale")
		t.expect(b.Font == (roblox.Enum.Font :: any)[env.theme.font], "the theme font")
		local _, b2 = Ui.button(env, { text = "Shop", icon = "rbxassetid://1" })
		t.expect(b2:FindFirstChildOfClass("ImageLabel") ~= nil, "icon left of the label")
		local tip = Ui.iconButton(env, { icon = "rbxassetid://1", tip = "Shop" })
		local inner = tip:FindFirstChildOfClass("TextButton")
		t.expect(inner ~= nil and inner.Tooltip == "Shop", "icon-only with a tooltip")
	end)

	t.test("pills abbreviate and update", function()
		local pill, set = Ui.pill(env, { onPlus = function() end })
		local number = pill:FindFirstChildOfClass("TextLabel")
		t.expect(number ~= nil, "the counter")
		set(3400000)
		t.expect(number.Text == "3.4M", "abbreviated")
		t.expect(pill:FindFirstChildOfClass("TextButton") ~= nil, "the + shop button")
	end)

	t.test("panels are cards: header strip, title, close X, body", function()
		local panel, body, close = Ui.panel(env, { title = "Shop" })
		t.expect(panel:FindFirstChildOfClass("UIGradient") ~= nil, "card gradient")
		local header = panel:FindFirstChildOfClass("Frame")
		t.expect(header ~= nil, "coloured header strip")
		t.expect(body.Parent == panel and close ~= nil, "body and close X")
		t.expect(header:FindFirstChildOfClass("TextButton") ~= nil, "X in the header")
	end)
end
