-- AchievementLog (#1201): the Goals panel's log page under the Lune roblox fake — rows built on
-- the first render only, earned feats first and newest first, locked ones written "Not yet"
-- with an empty spot, the count, fixed-height rows and never-scaled phone text.
local roblox = require("@lune/roblox")
local Log = require("../templates/simulator/src/client/ui/AchievementLog")
local Achievements = require("../templates/simulator/src/shared/Achievements")
local Theme = require("../templates/simulator/src/shared/Theme")
local Config = require("../games/kite-rush/Config")

local function rig(): any
	local bumps = { n = 0 }
	local motion = {
		enabled = function()
			return true
		end,
		tween = function() end,
		scale = function()
			bumps.n += 1
		end,
	}
	local env = { rbx = roblox, motion = motion, theme = Theme, phone = true }
	return Log.new(env, { config = Config, rules = Achievements }), bumps
end

return function(t)
	t.test("rows come on the first render and are only restyled after", function()
		local log = rig()
		local empty = #log.frame:GetDescendants()
		log.render({})
		local built = #log.frame:GetDescendants()
		t.expect(built > empty, "rows built on first render")
		log.render({ ["hatch:10"] = 5 })
		t.expect(#log.frame:GetDescendants() == built, "no instance per render")
		for _, label in log.frame:GetDescendants() do
			if label:IsA("TextLabel") then
				t.expect(not label.TextScaled and label.TextSize >= 14, "no TextScaled, 14+")
			end
		end
	end)

	t.test("earned newest first with medallions, then locked rows written Not yet", function()
		local log, bumps = rig()
		log.render({ ["hatch:10"] = 5 })
		log.render({ ["hatch:10"] = 5, ["badge:firstHatch"] = 9 })
		local total = #Achievements.list(Config)
		t.expect(log.frame.Count.Text == string.format(Achievements.TEXT.count, 2, total), "count")
		local badge, hatch = log.frame["badge:firstHatch"], log.frame["hatch:10"]
		local locked = log.frame["rebirth:1"]
		t.expect(badge.LayoutOrder < hatch.LayoutOrder, "newest first")
		t.expect(hatch.LayoutOrder < locked.LayoutOrder, "earned before locked")
		t.expect(badge.Size.Y.Offset == Log.ROW, "fixed-height rows")
		local state = locked:FindFirstChild("State", true)
		t.expect(state.Visible and state.Text == Achievements.TEXT.locked, "locked says so")
		t.expect(locked:FindFirstChild("Spot", true).Visible, "an empty spot")
		t.expect(not badge:FindFirstChild("State", true).Visible, "earned rows don't")
		t.expect(bumps.n >= 1, "the new badge's medallion bumps")
	end)
end
