-- The Mega-Wurm on screen (#1017): drawn on the server's own path, its ring beads sit exactly
-- the counting reach from each ring's centre, and it shows only while it erupts.
local roblox = require("@lune/roblox")
local WurmPath = require("../templates/simulator/src/shared/WurmPath")
local WurmView = require("../templates/simulator/src/client/WurmView")

return function(t)
	t.test("head and rings follow the server's path; hidden when it isn't out", function()
		local workspace = roblox.Instance.new("Folder")
		local view = WurmView.new({
			rbx = roblox,
			path = WurmPath,
			into = workspace,
			every = 1800,
			rings = 4,
			reach = 8,
		})
		local now = 1800 * 7 + 100.25
		view.step(now, true)
		t.expect(view.model.Parent == workspace)
		local head, want = view.model:FindFirstChild("Head").CFrame.Position, WurmPath.head(7, now)
		t.expect(
			math.abs(head.X - want.X) + math.abs(head.Y - want.Y) + math.abs(head.Z - want.Z) < 1e-3
		)
		local beads, centres = 0, {}
		for r = 1, 4 do
			centres[r] = WurmPath.ring(7, now, r)
		end
		for _, part in view.model:GetChildren() do
			if part.Name == "Ring" then
				beads += 1
				local near = math.huge
				for _, c in centres do
					local p = part.CFrame.Position
					near = math.min(
						near,
						math.abs(WurmPath.distance({ X = p.X, Y = p.Y, Z = p.Z }, c) - 8)
					)
				end
				t.expect(near < 1e-3, `bead {near} off the reach`)
			end
		end
		t.expect(beads == 4 * WurmView.RING_BEADS and #view.model:GetChildren() < 60)
		view.step(now, false)
		t.expect(view.model.Parent == nil)
	end)
end
