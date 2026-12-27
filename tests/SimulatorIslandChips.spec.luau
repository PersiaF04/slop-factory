-- The AFK island's paper-craft chips (#1190): the rate and timer chips mirror the server's
-- numbers, and Back is a small pressable corner chip.
local roblox = require("@lune/roblox")
local AfkChips = require("../templates/simulator/src/shared/AfkChips")
local Icons = require("../templates/simulator/src/shared/Icons")
local IslandChips = require("../templates/simulator/src/client/ui/IslandChips")
local Rules = require("../templates/simulator/src/shared/Rules")
local Theme = require("../templates/simulator/src/shared/Theme")

local TEXT = { rate = "+%s/min", back = "Back" }

local function rig()
	local pressed, placed = {}, {}
	local gui = roblox.Instance.new("ScreenGui")
	local motion = {
		enabled = function()
			return true
		end,
		press = function(button, visual)
			table.insert(pressed, { button = button, visual = visual })
			return function() end
		end,
		scale = function() end,
	}
	local chips = IslandChips.mount({
		rbx = roblox,
		theme = Theme,
		icons = Icons,
		clock = AfkChips.timer,
		motion = motion,
		phone = true,
		abbreviate = Rules.abbreviate,
	}, {
		gui = gui,
		text = TEXT,
		slots = { afkRate = "rate", afkClock = "clock", afkBack = "back" },
		fit = function(node, at)
			placed[node.Name] = at
		end,
	})
	return {
		gui = gui,
		chips = chips,
		pressed = pressed,
		placed = placed,
	}
end

return function(t)
	t.test("the rate, timer and Back chips sit in their slots", function()
		local r = rig()
		t.expect(r.placed.Rate == "rate" and r.placed.Timer == "clock", "chips use their slots")
		t.expect(r.placed.Back == "back", "Back sits in its corner slot")
		local back = r.gui:FindFirstChild("Back")
		t.expect(back:IsA("TextButton") and back.Text == "", "the hit area is the button")
		t.expect(back:FindFirstChildWhichIsA("UISizeConstraint").MinSize.X >= 44, "44pt target")
		local label = back:FindFirstChild("Value", true)
		t.expect(label.Text == "Back" and label.TextSize >= 14, "a readable label on a phone")
		t.expect(r.pressed[1].button == back, "Back squashes on press, gamepad and touch alike")
		t.expect(back:FindFirstChild("Icon", true) ~= nil, "a drawn arrow medallion, no emoji")
	end)

	t.test("set mirrors the server's rate and the visit clock", function()
		local r = rig()
		r.chips.set(1200, 3725)
		local rate = r.gui.Rate:FindFirstChild("Value", true)
		local timer = r.gui.Timer:FindFirstChild("Value", true)
		t.expect(rate.Text == "+1.2K/min", `the rate reads per minute ({rate.Text})`)
		t.expect(timer.Text == "1:02:05", "the timer reads h:mm:ss")
		local face = r.gui.Rate:FindFirstChild("Face")
		local paper = roblox.Color3.fromHex(Theme.base.paper)
		t.expect(face.BackgroundColor3 == paper, "a paying chip is paper")
		r.chips.set(0, 4000)
		t.expect(face.BackgroundColor3 ~= paper, "a capped visit's chip dims to kraft")
	end)
end
