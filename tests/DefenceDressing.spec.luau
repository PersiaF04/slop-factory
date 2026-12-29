-- The Defence arena's set dressing (#1611 art pass): decor only, under its part budget,
-- clear of the routes and pads, and the placeholder Seam slab hidden.
local roblox = require("@lune/roblox")
local DefenceDressing = require("../templates/simulator/src/server/DefenceDressing")
local DefenceWorld = require("../templates/simulator/src/server/DefenceWorld")
local L = require("../templates/simulator/src/shared/DefenceLayout")

local function dressed(tree: any?)
	local root = roblox.Instance.new("Model")
	local built = DefenceWorld.build(roblox, root)
	return DefenceDressing.dress(roblox, root, built.arena, tree), built
end

return function(t)
	t.test("every dressing part is anchored decor, under the budget", function()
		local model = dressed()
		local parts = 0
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				parts += 1
				t.expect(
					p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch,
					p.Name .. " is decor"
				)
			end
		end
		t.expect(parts > 100 and parts <= DefenceDressing.BUDGET, `{parts} parts within the budget`)
	end)

	t.test(
		"it sits beside the arena, not inside the Persistent model, and hides the Seam slab",
		function()
			local model, built = dressed()
			t.expect(model.Parent == built.arena.Parent, "a sibling of the arena")
			t.expect(
				built.arena:FindFirstChild("TornSeam").Transparency == 1,
				"the placeholder slab is hidden"
			)
		end
	)

	t.test("no tree or lantern stands in a route channel or on a pad", function()
		local model = dressed()
		local s = DefenceWorld.SITE
		for _, p in model:GetChildren() do
			if p.Name == "Trunk" or p.Name == "Tree" or p.Name == "LanternPost" then
				local x, z = p.CFrame.Position.X - s.x, p.CFrame.Position.Z - s.z
				local gap = math.min(L.gap("main", x, z), L.gap("branch", x, z))
				t.expect(gap > L.PATH_WIDTH / 2 + 1, `{p.Name} at {x}, {z} is clear of the channel`)
				for _, pad in L.PADS do
					t.expect(
						math.abs(pad.x - x) > L.PAD_SIZE / 2 or math.abs(pad.z - z) > L.PAD_SIZE / 2,
						"off the pads"
					)
				end
			end
		end
	end)

	-- Persia, 12-29: "i just see a bunch of eggs" (two pastel balls on a stick per tree).
	t.test("with the map's tree mesh, every tree is a scaled clone and no ball canopies", function()
		local proto = roblox.Instance.new("MeshPart")
		proto.Size = roblox.Vector3.new(70, 71, 57)
		local model = dressed(proto)
		local trees, balls = 0, 0
		for _, p in model:GetChildren() do
			if p.Name == "Tree" then
				trees += 1
				t.expect(
					p:IsA("MeshPart") and p.Size.Y >= 12 and p.Size.Y <= 17,
					"a board-sized tree"
				)
				t.expect(p.Anchored and not p.CanCollide and not p.CanQuery, "decor")
			elseif p.Name == "Canopy" or p.Name == "Trunk" then
				balls += 1
			end
		end
		t.expect(trees > 20, `{trees} trees`)
		t.expect(balls == 0, "no egg trees left")
		t.expect(proto.Parent == nil, "the prototype stays where it was")
	end)
end
