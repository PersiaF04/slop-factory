-- Boot harness, part 3 (#1756): the instance surface a boot needs beyond @lune/roblox, checked
-- on its own: computed properties, pivots, tweens that land their goal, newer enums.
local roblox = require("@lune/roblox") :: any
local Instances = require("./boot/Instances")

return function(t)
	t.test("new instances read like the engine's; pivots and tweens move them", function()
		Instances.install()
		local new, Enum = Instances.globals.Instance.new, Instances.globals.Enum
		local label = new("TextLabel")
		t.expect(label.AbsoluteSize.X > 0 and label.TextBounds.Y > 0, "computed GUI sizes")
		local model, part = new("Model"), new("Part")
		part.Parent = model
		model:PivotTo(roblox.CFrame.new(0, 10, 0))
		t.expect(part.CFrame.Position.Y == 10 and model:GetPivot().Position.Y == 10)
		local service = roblox.Instance.new("DataModel"):GetService("TweenService")
		service:Create(label, {}, { TextTransparency = 0.5 }):Play()
		t.expect(label.TextTransparency == 0.5, "Play lands the goal")
		local bad = service:Create(label, {}, { NotAProperty = 1 })
		t.expect(not pcall(bad.Play), "a goal the instance lacks fails")
		t.expect(Enum.PreferredInput.Touch.Name == "Touch" and Enum.KeyCode.A ~= nil)
		local image = new("ImageLabel")
		t.expect(image.ImageContent.SourceType == Enum.ContentSourceType.None)
	end)
end
