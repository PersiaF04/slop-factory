-- QuestLine (#1144): the goal rail's paper strip shows the goal, its count and how close it is.
local QuestLine = require("../templates/simulator/src/client/ui/QuestLine")
local Rules = require("../templates/simulator/src/shared/Rules")
local Lines = require("../templates/simulator/src/shared/QuestLine")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any

local function rig(): (any, (any?, any?) -> (), { now: number })
	local clock = { now = 0 }
	local frame = roblox.Instance.new("Frame")
	local set = QuestLine.dress({
		rbx = roblox,
		theme = Theme,
		rules = Lines,
		text = Rules.GOAL_TEXT.count,
		abbreviate = Rules.abbreviate,
		clock = function()
			return clock.now
		end,
		flash = 0.6,
		phone = true,
	}, frame)
	return frame, set, clock
end

local function hex(token: string): any
	return roblox.Color3.fromHex(Theme.base[token])
end

return function(t)
	t.test("the strip reads the goal and its count in Theme type, phone-sized", function()
		local frame, set = rig()
		local slot = { text = "Unlock Cloud Isle", fill = 0.64, effect = "fill" }
		set(slot, { have = 3200, need = 5000 })
		local goal, count = frame.Text.Goal, frame.Text.Count
		t.expect(goal.Text == "Unlock Cloud Isle" and count.Text == "3.2K/5.0K" and count.Visible)
		t.expect(goal.TextSize >= 14 and count.TextSize >= 14, "never below 14 on a phone")
		t.expect(not goal.TextScaled and goal.TextTruncate == roblox.Enum.TextTruncate.AtEnd)
		local flex = goal:FindFirstChildOfClass("UIFlexItem")
		local fits = count.AutomaticSize == roblox.Enum.AutomaticSize.X -- the count fits its text
		t.expect(fits and flex.FlexMode == roblox.Enum.UIFlexMode.Fill, "the goal takes the rest")
		t.expect(frame.Fill.Size == roblox.UDim2.fromScale(0.64, 1), "the fill shows how close")
		t.expect(
			frame.BackgroundColor3 == hex("paper") and frame.Fill.BackgroundColor3 == hex("accent")
		)
	end)

	t.test("near done glows gold, a finish flashes, in reach turns buy green", function()
		local frame, set, clock = rig()
		local fill, rim = frame.Fill, frame.UIStroke
		local function at(effect: string, progress: number)
			set(
				{ text = "y", fill = progress, effect = effect },
				{ progress = progress, have = 1, need = 9 }
			)
		end
		at("pulse", 0.85)
		t.expect(fill.BackgroundColor3 == hex("premium") and rim.Color == hex("premium"), "glows")
		at("celebrate", 0.1)
		clock.now = 0.5
		at("fill", 0.1)
		t.expect(fill.BackgroundColor3 == hex("premium"), "still lit inside the flash")
		clock.now = 0.7
		at("fill", 0.1)
		t.expect(fill.BackgroundColor3 == hex("accent") and rim.Color == hex("kraft"), "settles")
		at("fill", 1)
		t.expect(fill.BackgroundColor3 == hex("buy"), "ready")
	end)
end
