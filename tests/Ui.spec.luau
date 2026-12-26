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
end
