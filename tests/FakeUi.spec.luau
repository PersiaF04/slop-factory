-- The fake engine for client ui specs (#1167): parenting, lookups, signals and Destroy behave
-- the way the Kite Dive modules rely on.
local FakeUi = require("./FakeUi")

return function(t)
	t.test("children, lookups by name and class, and Destroy", function()
		local rbx, made = FakeUi.world()
		local folder, part, sound =
			rbx.Instance.new("Folder"), rbx.Instance.new("Part"), rbx.Instance.new("Sound")
		part.Name, part.Parent, sound.Parent = "Bead", folder, folder
		t.expect(#folder:GetChildren() == 2 and folder:FindFirstChild("Bead") == part, "found")
		t.expect(folder:FindFirstChildOfClass("Sound") == sound and #made == 3, "by class")
		sound:Play()
		part:Destroy()
		t.expect(sound.played == 1 and part.destroyed and #folder:GetChildren() == 1, "gone")
		t.expect(#FakeUi.all(made, "Part") == 1 and #FakeUi.all(made, "Part", true) == 0, "all")
	end)

	t.test("signals fire their connections until disconnected", function()
		local s, got = FakeUi.signal(), {}
		local c = s:Connect(function(x)
			table.insert(got, x)
		end)
		s:Fire(1)
		c.Disconnect()
		s:Fire(2)
		t.expect(#got == 1 and got[1] == 1, "once")
	end)
end
