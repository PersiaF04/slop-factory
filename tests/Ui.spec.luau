-- Ui (#778): the shared themed primitives build the promised look.
local fs = require("@lune/fs")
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

	t.test("buttons are chunky: corner, gradient, stroke and a press scale, no shadow", function()
		local tapped = 0
		local wrap, b = Ui.button(env, {
			text = "Train",
			onTap = function()
				tapped += 1
			end,
		})
		-- No drop shadow under the button (Persia, 12-27: "genuine ai slop").
		t.expect(wrap:FindFirstChildOfClass("Frame") == nil, "no shadow frame under the button")
		t.expect(b:FindFirstChildOfClass("UICorner") ~= nil, "rounded")
		t.expect(b:FindFirstChildOfClass("UIGradient") ~= nil, "lighter top")
		local stroke = b:FindFirstChildOfClass("UIStroke")
		t.expect(stroke and stroke.Thickness == env.theme.stroke, "3 px dark stroke")
		t.expect(b.Font == (roblox.Enum.Font :: any)[env.theme.font], "the theme font")
		-- The text's own edge is thin (#1562), never the old 2 px blob.
		for _, s in b:GetChildren() do
			if
				s.ClassName == "UIStroke"
				and s.ApplyStrokeMode == roblox.Enum.ApplyStrokeMode.Contextual
			then
				t.expect(s.Thickness == Ui.edge(b.TextSize) and s.Thickness <= 1.5, "thin ink edge")
			end
		end
		t.expect(Ui.edge(14) == 1 and Ui.edge(24) == 1.5, "1 px under 18 px")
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

	t.test("a pill's count rolls to a new number, once per new number", function()
		local made: { { target: any, info: any, goal: any } } = {}
		local tweens = {
			Create = function(_, target: any, info: any, goal: any)
				table.insert(made, { target = target, info = info, goal = goal })
				return { Play = function() end }
			end,
		}
		-- Lune's roblox library has no TweenInfo; a stand-in keeps the time to check.
		local rbx = setmetatable({
			TweenInfo = {
				new = function(time: number)
					return { Time = time }
				end,
			},
		}, { __index = roblox })
		local pill, set = Ui.pill(
			{ rbx = rbx, theme = env.theme, on = env.on, tweens = tweens },
			{}
		)
		local number = pill:FindFirstChildOfClass("TextLabel")
		local shown = pill:FindFirstChild("Shown")
		set(1500)
		t.expect(#made == 1 and made[1].target == shown, "one tween on the shown count")
		t.expect(made[1].goal.Value == 1500, "heading for the new number")
		t.expect(made[1].info.Time == Ui.COUNT_SECONDS, "over the count time")
		t.expect(number.Text == "0", "the text waits for the count")
		shown.Value = 750 -- the tween part way
		fire(shown, "Changed")
		t.expect(number.Text == "750", "and redraws as it rolls")
		set(1500)
		t.expect(#made == 1, "setting the same number every frame starts no new tween")
		set(2500000)
		t.expect(#made == 2 and made[2].goal.Value == 2500000, "a new number rolls again")
		shown.Value = 2500000
		fire(shown, "Changed")
		t.expect(number.Text == "2.5M", "landing abbreviated")
	end)

	t.test("panels are cards: header strip, title, close X, body", function()
		local panel, body, close = Ui.panel(env, { title = "Shop" })
		t.expect(panel:FindFirstChildOfClass("UIGradient") ~= nil, "card gradient")
		local header = panel:FindFirstChildOfClass("Frame")
		t.expect(header ~= nil, "coloured header strip")
		t.expect(body.Parent == panel and close.Text == "X", "body and close X")
		t.expect(find(header, "TextButton") == close, "X in the header")
	end)

	t.test("an opening panel slides up into its place with a bounce", function()
		local made: { any } = {}
		local tweens = {
			Create = function(_, target: any, info: any, goal: any)
				local tween: any = { target = target, info = info, goal = goal, cancelled = false }
				tween.handle = {
					PlaybackState = roblox.Enum.PlaybackState.Playing,
					Play = function() end,
					Cancel = function()
						tween.cancelled = true
					end,
				}
				table.insert(made, tween)
				return tween.handle
			end,
		}
		local rbx = setmetatable({
			TweenInfo = {
				new = function(time: number, style: any)
					return { Time = time, EasingStyle = style }
				end,
			},
		}, { __index = roblox })
		local panel = Ui.panel(
			{ rbx = rbx, theme = env.theme, on = env.on, tweens = tweens },
			{ title = "Shop" }
		)
		local place = roblox.UDim2.fromScale(0.5, 0.4)
		panel.Visible, panel.Position = false, place
		fire(panel, "Changed", "Visible")
		t.expect(#made == 0, "closing never slides")
		panel.Visible = true
		fire(panel, "Changed", "Visible")
		t.expect(
			panel.Position == place + roblox.UDim2.fromOffset(0, Ui.OPEN_SLIDE),
			"starts below its place"
		)
		t.expect(#made == 1 and made[1].target == panel, "one slide")
		t.expect(made[1].goal.Position == place, "up to the place the template laid out")
		t.expect(made[1].info.Time == Ui.OPEN_SECONDS, "over the open time")
		t.expect(made[1].info.EasingStyle == roblox.Enum.EasingStyle.Back, "overshooting a little")
		fire(panel, "Changed", "Position")
		t.expect(#made == 1, "other properties start nothing")
		panel.Visible = false -- closed mid-slide
		fire(panel, "Changed", "Visible")
		t.expect(made[1].cancelled and panel.Position == place, "closing cancels and puts it back")
		panel.Visible = true
		fire(panel, "Changed", "Visible")
		t.expect(
			#made == 2 and made[2].goal.Position == place,
			"the next open heads for the same place"
		)
		made[2].handle.PlaybackState = roblox.Enum.PlaybackState.Completed
		local moved = roblox.UDim2.fromScale(0.5, 0.3)
		panel.Position = moved -- landed, then the template moved the open card
		panel.Visible = false
		fire(panel, "Changed", "Visible")
		t.expect(
			not made[2].cancelled and panel.Position == moved,
			"a landed card stays put on close"
		)
	end)
	t.test("with reduced motion every Ui motion snaps, read live", function()
		local made = 0
		local tweens = {
			Create = function()
				made += 1
				return { Play = function() end }
			end,
		}
		local rbx = setmetatable({
			TweenInfo = {
				new = function(time: number)
					return { Time = time }
				end,
			},
		}, { __index = roblox })
		local reduced = true
		local calm = {
			rbx = rbx,
			theme = env.theme,
			on = env.on,
			tweens = tweens,
			reducedMotion = function()
				return reduced
			end,
		}
		local _, b = Ui.button(calm, { text = "Train" })
		fire(b, "InputBegan", { UserInputState = roblox.Enum.UserInputState.Begin })
		t.expect(math.abs(b:FindFirstChildOfClass("UIScale").Scale - 0.94) < 1e-4, "press snaps")
		local pill, set = Ui.pill(calm, {})
		set(1200)
		t.expect(pill:FindFirstChildOfClass("TextLabel").Text == "1.2K", "the count snaps")
		local panel = Ui.panel(calm, { title = "Shop" })
		local place = roblox.UDim2.fromScale(0.5, 0.4)
		panel.Position, panel.Visible = place, true
		fire(panel, "Changed", "Visible")
		t.expect(panel.Position == place, "a panel opens in place")
		t.expect(made == 0, "no tween at all")
		reduced = false -- the player turns it off
		set(5000)
		t.expect(made == 1, "motion is back at once")
	end)
	t.test(
		"templates with the Accessibility panel hand Ui the synced reduced-motion switch",
		function()
			for _, template in fs.readDir("templates") do
				local path = `templates/{template}/src/client/init.client.luau`
				local client = if fs.isFile(path) then fs.readFile(path) else ""
				if
					client:find("AccessibilityPanel.mount(", 1, true)
					and client:find("local env = {", 1, true)
				then
					t.expect(
						client:find("reducedMotion = function()", 1, true) ~= nil,
						`{template}: Ui env passes reducedMotion`
					)
					t.expect(
						client:find("accessibilitySync.OnClientEvent:Connect", 1, true) ~= nil,
						`{template}: reducedMotion follows AccessibilitySync`
					)
				end
			end
		end
	)
end
