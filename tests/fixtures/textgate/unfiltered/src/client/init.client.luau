-- Deliberately unfiltered: shows a player's typed sign text as-is. TextGate must flag it.
local box = Instance.new("TextBox")
local sign = Instance.new("TextLabel")
box.FocusLost:Connect(function()
	sign.Text = box.Text
end)
