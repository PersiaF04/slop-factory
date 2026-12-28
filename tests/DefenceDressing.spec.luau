-- The Defence arena's set dressing (#1611 art pass): decor only, under its part budget,
-- clear of the routes and pads, and the placeholder Seam slab hidden.
local roblox = require("@lune/roblox")
local DefenceDressing = require("../templates/simulator/src/server/DefenceDressing")
local DefenceWorld = require("../templates/simulator/src/server/DefenceWorld")
local L = require("../templates/simulator/src/shared/DefenceLayout")

local function dressed()
	local root = roblox.Instance.new("Model")
	local built = DefenceWorld.build(roblox, root)
	return DefenceDressing.dress(roblox, root, built.arena), built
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
		t.expect(parts > 20 and parts <= DefenceDressing.BUDGET, `{parts} parts within the budget`)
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
end
