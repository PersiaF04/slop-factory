-- UiRetentionStrip (#1564): always-visible 4-chip retention goal strip on the HUD.
local Config = require("../games/kite-rush/Config")
local RetentionGoals = require("../templates/simulator/src/shared/RetentionGoals")
local RetentionStrip = require("../templates/simulator/src/client/ui/RetentionStrip")
local Theme = require("../templates/simulator/src/shared/Theme")
local roblox = require("@lune/roblox") :: any

return function(t)
	t.test("RetentionStrip shows all four goals and routes taps to daily or quests", function()
		local opened, handlers: { [string]: () -> () } = {}, {}
		local frame = roblox.Instance.new("Frame")
		local set = RetentionStrip.mount({ rbx = roblox }, {
			logic = RetentionGoals,
			theme = Theme,
			config = Config,
			phone = true,
			tap = function(btn, fn)
				handlers[btn.Name] = fn
			end,
			open = function(panel)
				table.insert(opened, panel)
			end,
		}, frame)
		set({
			gifts = { started = 1000, claimed = {} },
			spinLeft = 0,
			streak = { day = 2, ready = true },
			quests = { done = 1, total = 3, claimable = 1 },
		}, 1240)
		t.expect(frame:FindFirstChild("Goal_gift").Text == "Gift ready!")
		t.expect(frame:FindFirstChild("Goal_quests").Text == "1 quest ready!")
		handlers.Goal_gift()
		handlers.Goal_quests()
		t.expect(opened[1] == "daily" and opened[2] == "quests", "routes taps to panels")
	end)
end
