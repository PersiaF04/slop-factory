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
	-- #1164: the hyper-detailed Wurm. With WurmMeshes the head and body are the generated meshes:
	-- no ball eyes, the mouth stays on the head, and each body ring faces the piece ahead of it.
	t.test("WurmMeshes swaps the balls for the meshed head and body rings", function()
		local models = roblox.Instance.new("Folder")
		local headModel = roblox.Instance.new("Model")
		headModel.Name, headModel.Parent = "Head", models
		local plates = roblox.Instance.new("Part")
		plates.Name, plates.Parent = "Plates", headModel
		local mouth = roblox.Instance.new("Part")
		mouth.Name, mouth.CFrame, mouth.Parent =
			"Mouth", roblox.CFrame.new(0, -1.6, -2.2), headModel
		local ringModel = roblox.Instance.new("Model")
		ringModel.Name, ringModel.Parent = "Segment", models
		local ring = roblox.Instance.new("Part")
		ring.Name, ring.Size, ring.Parent = "Body", roblox.Vector3.new(14.4, 11.7, 12), ringModel
		local view = WurmView.new({
			rbx = roblox,
			path = WurmPath,
			into = roblox.Instance.new("Folder"),
			every = 1800,
			rings = 4,
			reach = 8,
			models = models,
		})
		local now = 1800 * 7 + 100.25
		view.step(now, true)
		t.expect(view.model:FindFirstChild("Eye") == nil, "the meshed head has its own eyes")
		local head = view.model:FindFirstChild("Head")
		local want = WurmPath.head(7, now)
		local at = head.CFrame.Position
		t.expect(math.abs(at.X - want.X) + math.abs(at.Y - want.Y) + math.abs(at.Z - want.Z) < 1e-3)
		local m = head.CFrame:ToObjectSpace(view.model:FindFirstChild("Mouth").CFrame).Position
		t.expect(math.abs(m.Y + 1.6) + math.abs(m.Z + 2.2) < 1e-3, "the mouth rides on the head")
		local segments = 0
		for _, part in view.model:GetChildren() do
			if part.Name == "Segment" then
				segments += 1
				t.expect(part.Size.Z < 12 + 1e-3, "rings taper down the body")
			end
		end
		t.expect(segments == WurmPath.SEGMENTS)
		-- Ring 1 faces the head: lookAt the head plus the quarter turn that lays its barrel (mesh
		-- X) along the path. Compared frame to frame, not by direction: Lune's lookAt differs.
		local first = WurmPath.segment(7, now, 1)
		local p = roblox.Vector3.new(first.X, first.Y, first.Z)
		local want1 = roblox.CFrame.lookAt(p, roblox.Vector3.new(want.X, want.Y, want.Z))
			* roblox.CFrame.Angles(0, math.pi / 2, 0)
		local seg1
		for _, part in view.model:GetChildren() do
			if part.Name == "Segment" and (part.CFrame.Position - p).Magnitude < 1e-3 then
				seg1 = part
			end
		end
		t.expect(seg1 ~= nil, "ring 1 sits on the path")
		local off = seg1.CFrame.RightVector - want1.RightVector
		t.expect(off.Magnitude < 1e-3, "ring 1's barrel points along the path at the head")
	end)
	t.test("a sand ripple marks the next breach until the head breaks through", function()
		local view = WurmView.new({
			rbx = roblox,
			path = WurmPath,
			into = roblox.Instance.new("Folder"),
			every = 1800,
			rings = 4,
			reach = 8,
		})
		local dive = 1800 * 7 // WurmPath.DIVE * WurmPath.DIVE + WurmPath.DIVE -- a dive's start
		view.step(dive + 1, true)
		local ripple, want = view.model:FindFirstChild("Ripple"), WurmPath.ripple(7, dive + 1)
		t.expect(ripple and want, "the ripple shows while it lurks")
		local at = ripple.CFrame.Position
		t.expect(math.abs(at.X - want.X) + math.abs(at.Z - want.Z) < 1e-3, "over the breach")
		t.expect(math.abs(at.Y - want.Y) < 1, "on the sand")
		view.step(dive + WurmPath.DIVE / 2, true) -- mid-arc: out of the sand
		t.expect(view.model:FindFirstChild("Ripple") == nil, "gone once it's out")
	end)
end
