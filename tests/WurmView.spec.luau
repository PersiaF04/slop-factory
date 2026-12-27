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
		for _, part in view.model:GetDescendants() do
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
	-- #1164: the rings were faint dots nobody could find.
	t.test("rings are big pulsing hoops and the nearest wears the one Highlight", function()
		local lively = true
		local view = WurmView.new({
			rbx = roblox,
			path = WurmPath,
			into = roblox.Instance.new("Folder"),
			every = 1800,
			rings = 4,
			reach = 8,
			lively = function()
				return lively
			end,
			highlight = function()
				return roblox.Instance.new("Highlight")
			end,
		})
		local now = 1800 * 7 + 100.25
		local third = WurmPath.ring(7, now, 3)
		view.step(now, true, third)
		t.expect(view.glow:IsA("Highlight") and view.glow.Adornee == view.hoops[3], "marks ring 3")
		local bead = view.hoops[1]:FindFirstChild("Ring")
		t.expect(bead.Size.X >= WurmView.BEAD and bead.Material == roblox.Enum.Material.Neon)
		lively = false
		view.step(now, true, third)
		t.expect(math.abs(bead.Size.X - WurmView.BEAD) < 1e-4, "no pulse under reduced motion")
		local highlights = 0
		for _, d in view.model:GetDescendants() do
			highlights += if d:IsA("Highlight") then 1 else 0
		end
		t.expect(highlights == 1, "one Highlight, moved between rings")
	end)
	t.test(
		"a hit bursts the nearest ring and flinches the head, still under reduced motion",
		function()
			local lively = true
			local view = WurmView.new({
				rbx = roblox,
				path = WurmPath,
				into = roblox.Instance.new("Folder"),
				every = 1800,
				rings = 4,
				reach = 8,
				lively = function()
					return lively
				end,
			})
			local now = 1800 * 7 + 100.25
			view.step(now, true, WurmPath.ring(7, now, 2))
			local still = view.head.CFrame
			local spark = view.burst(now)
			t.expect(spark:IsA("ParticleEmitter") and not spark.Enabled, "emitted on demand only")
			t.expect(spark.Parent.Parent == view.hoops[2], "from the ring you flew through")
			view.step(now + 0.05, true, nil)
			local jerked = view.head.CFrame
			view.burst(now)
			lively = false
			view.step(now + 0.05, true, nil)
			local calm = view.head.CFrame
			t.expect(jerked.LookVector:Dot(calm.LookVector) < 0.9999, "the head jerks on a hit")
			t.expect(still ~= nil and calm.Position == jerked.Position, "the flinch only turns it")
		end
	)
end
