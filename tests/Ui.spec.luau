-- Ui (#778): the shared themed primitives build the promised look.
local roblox = require("@lune/roblox")
local Theme = require("../packages/framework/src/Theme")
local Ui = require("../packages/framework/src/Ui")

-- Lune has no GUI events: record what Ui connects so a spec can fire it.
-- Instances are userdata wrappers, equal by == but not as table keys, so keep a list.
local wired: { { node: any, event: string, fn: (...any) -> () } } = {}
local function fire(node: any, event: string, ...: any)
	for _, w in wired do
		if w.node == node and w.event == event then
			w.fn(...)
		end
	end
end

-- First descendant of a class (Ui nests buttons in a shadow wrapper).
local function find(root: any, class: string): any
	for _, node in root:GetDescendants() do
		if node.ClassName == class then
			return node
		end
	end
	return nil
end

return function(t)
	local env = {
		rbx = roblox,
		theme = Theme.fromSpec({ primary = "#4dabf7", accent = "#ffd43b" }),
		on = function(node: any, event: string, fn: any)
			table.insert(wired, { node = node, event = event, fn = fn })
		end,
	}

	t.test("buttons are chunky: corner, gradient, stroke, shadow and a press scale", function()
		local tapped = 0
		local wrap, b = Ui.button(env, {
			text = "Train",
			onTap = function()
				tapped += 1
			end,
		})
		t.expect(
			wrap:FindFirstChildOfClass("Frame") ~= nil,
			"a darker shadow frame under the button"
		)
		t.expect(b:FindFirstChildOfClass("UICorner") ~= nil, "rounded")
		t.expect(b:FindFirstChildOfClass("UIGradient") ~= nil, "lighter top")
		local stroke = b:FindFirstChildOfClass("UIStroke")
		t.expect(stroke and stroke.Thickness == env.theme.stroke, "3 px dark stroke")
		t.expect(b.Font == (roblox.Enum.Font :: any)[env.theme.font], "the theme font")
		local scale = b:FindFirstChildOfClass("UIScale")
		fire(b, "InputBegan", { UserInputState = roblox.Enum.UserInputState.Begin })
		t.expect(math.abs(scale.Scale - 0.94) < 1e-4, "press shrinks")
		fire(b, "InputEnded")
		t.expect(scale.Scale == 1, "and springs back")
		fire(b, "Activated")
		t.expect(tapped == 1, "tap runs onTap")
	end)

	t.test("a labelled icon sits in the padding left of the text", function()
		local _, b = Ui.button(env, { text = "Shop", icon = "rbxassetid://1" })
		local icon = b:FindFirstChildOfClass("ImageLabel")
		local pad = b:FindFirstChildOfClass("UIPadding").PaddingLeft.Offset
		-- Children are inset by the padding, so the icon's edges are pad + its offset.
		t.expect(pad + icon.Position.X.Offset == 8, "8 px from the button's left edge")
		t.expect(pad + icon.Position.X.Offset + icon.Size.X.Offset < pad, "clear of the text")
		t.expect(icon.AnchorPoint.Y == 0.5 and icon.Position.Y.Scale == 0.5, "mid-height")
	end)

	t.test("an icon alone is centred, with a hover tip", function()
		local wrap = Ui.iconButton(env, { icon = "rbxassetid://1", tip = "Shop" })
		local inner = wrap:FindFirstChildOfClass("TextButton")
		local alone = inner:FindFirstChildOfClass("ImageLabel")
		t.expect(alone.AnchorPoint == roblox.Vector2.new(0.5, 0.5), "centred anchor")
		t.expect(alone.Position == roblox.UDim2.fromScale(0.5, 0.5), "centred in the square")
		local tip = wrap:FindFirstChild("Tip")
		t.expect(tip.Text == "Shop" and not tip.Visible, "a hidden tip")
		fire(inner, "MouseEnter")
		t.expect(tip.Visible, "hover shows it")
		fire(inner, "SelectionLost")
		t.expect(not tip.Visible, "leaving hides it")
	end)

	t.test("pills abbreviate, update and fit their children", function()
		local pill, set = Ui.pill(env, { onPlus = function() end })
		local number = pill:FindFirstChildOfClass("TextLabel")
		set(3400000)
		t.expect(number.Text == "3.4M", "abbreviated")
		t.expect(number.Size == roblox.UDim2.new(0, 0, 1, 0), "pill-high, width from the text")
		t.expect(number.AutomaticSize == roblox.Enum.AutomaticSize.X, "grows with the number")
		local plus = find(pill, "TextButton").Parent
		t.expect(plus.Size == roblox.UDim2.fromScale(1, 1), "the + is pill-high")
		t.expect(plus:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil, "and square")
	end)

	t.test("panels are cards: header strip, title, close X, body", function()
		local panel, body, close = Ui.panel(env, { title = "Shop" })
		t.expect(panel:FindFirstChildOfClass("UIGradient") ~= nil, "card gradient")
		local header = panel:FindFirstChildOfClass("Frame")
		t.expect(header ~= nil, "coloured header strip")
		t.expect(body.Parent == panel and close.Text == "X", "body and close X")
		t.expect(find(header, "TextButton") == close, "X in the header")
	end)
end
