-- AchievementCard (#1201): the toast's paper card under the Lune roblox fake — built once and
-- hidden, fixed-size never-scaled phone text, one medallion per kind swapped (never rebuilt),
-- and a gated show that lands at once.
local roblox = require("@lune/roblox")
local Card = require("../templates/simulator/src/client/ui/AchievementCard")
local Achievements = require("../templates/simulator/src/shared/Achievements")
local Theme = require("../templates/simulator/src/shared/Theme")
local Config = require("../games/kite-rush/Config")

local defs = {}
for _, d in Achievements.list(Config) do
	defs[d.id] = d
end

local function rig(live: boolean): any
	local function enabled()
		return live
	end
	local function set(inst: any, _: string, goal: any)
		for k, v in goal do
			inst[k] = v
		end
	end
	local function close(_, done: () -> ())
		done()
	end
	local nop = function() end
	local motion = { enabled = enabled, tween = set, open = nop, scale = nop, close = close }
	return Card.new(
		{ rbx = roblox, motion = motion },
		{ theme = Theme, rules = Achievements, phone = true }
	)
end

return function(t)
	t.test("built once and hidden; show paints the feat and swaps the medallion", function()
		local card = rig(false)
		local root, before = card.root, #card.root:GetDescendants()
		t.expect(root.Visible == false, "hidden until a feat")
		for _, label in root:GetDescendants() do
			if label:IsA("TextLabel") then
				t.expect(not label.TextScaled and label.TextSize >= 14, "no TextScaled, 14+")
			end
		end
		card.show(defs["badge:firstHatch"])
		local kicker, title =
			root:FindFirstChild("Kicker", true), root:FindFirstChild("Title", true)
		t.expect(root.Visible and kicker.Text == Achievements.TEXT.badge, "up, as a badge")
		t.expect(title.Text == "First Hatch", title.Text)
		card.show(defs["rebirth:1"])
		local medal, lit = root:FindFirstChild("Medal", true), 0
		for _, icon in medal:GetChildren() do
			lit += if icon:IsA("Frame") and icon.Visible then 1 else 0
		end
		t.expect(#medal:GetChildren() == 5 and lit == 1, "four medallions, one showing")
		t.expect(root.Card.Position.Y.Scale == 0, "gated: lands at once, no slide")
		t.expect(#root:GetDescendants() == before, "no instance per toast")
		local hidden = false
		card.hide(function()
			hidden = true
		end)
		t.expect(hidden and not root.Visible, "hide folds it away, then calls back")
	end)
end
