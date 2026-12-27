-- A cutscene's letterbox (#1216) under the Lune roblox fake: two hidden ink bars, the caption
-- in the bottom one, a 44 pt paper Skip clear of the notch, text never under 14 on a phone.
local roblox = require("@lune/roblox")
local CutsceneBars = require("../templates/simulator/src/client/ui/CutsceneBars")
local Cutscene = require("../templates/simulator/src/shared/Cutscene")
local Theme = require("../templates/simulator/src/shared/Theme")

local function build(phone: boolean)
	local layer = roblox.Instance.new("ScreenGui")
	local env = { rbx = roblox, theme = Theme, text = Cutscene.TEXT, phone = phone }
	return CutsceneBars.new(env, layer), layer
end

return function(t)
	t.test("two hidden ink bars, top and bottom, the caption in the bottom one", function()
		local b, layer = build(true)
		t.expect(#layer:GetChildren() == 2 and not b.bars[1].Visible and not b.bars[2].Visible)
		t.expect(b.bars[1].AnchorPoint.Y == 0 and b.bars[2].AnchorPoint.Y == 1, "top and bottom")
		t.expect(b.bars[1].BackgroundColor3 == roblox.Color3.fromHex(Theme.base.ink), "ink")
		t.expect(b.caption.Parent == b.bars[2] and b.skip.Parent == b.bars[2])
		b.show(true)
		b.set(0.12, Cutscene.TEXT.keep)
		t.expect(b.bars[1].Visible and math.abs(b.bars[2].Size.Y.Scale - 0.12) < 1e-6)
		t.expect(b.caption.Visible and b.caption.Text == Cutscene.TEXT.keep, "captioned")
		b.set(0, nil)
		t.expect(not b.caption.Visible, "no caption between its times")
	end)
	t.test("Skip: a 44 pt tap, its text from the string table, clear of a notch", function()
		for _, phone in { true, false } do
			local b = build(phone)
			local floor = b.skip:FindFirstChildOfClass("UISizeConstraint") :: any
			t.expect(b.skip.Size.Y.Offset >= 44 and floor.MinSize.Y >= 44, "tap height")
			t.expect(floor.MinSize.X >= 44 and b.skip.Size.X.Scale > 0, "tap width, scaled")
			t.expect(b.skip.Text == Cutscene.TEXT.skip and b.skip.TextSize >= 14)
			t.expect(b.caption.TextSize >= 14 and not b.caption.TextScaled)
			b.place(44)
			t.expect(b.skip.Position.X.Offset == -CutsceneBars.SKIP.margin - 44, "notch")
		end
	end)
end
