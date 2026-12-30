-- CritterView (#1140): a critter's model in the one pooled ViewportFrame, shared by the rare
-- banner and the hatch reveal: show / turn / drop, and false when there is nothing to show.
local roblox = require("@lune/roblox")
local CritterView = require("../templates/simulator/src/client/ui/CritterView")

local function rig(lease: any?)
	local released, leased, models = {}, 0, roblox.Instance.new("Folder")
	local moth = roblox.Instance.new("Part")
	moth.Name, moth.Parent = "gale_moth", models
	local fx = {}
	function fx.lease()
		leased += 1
		return lease
	end
	function fx.release(i)
		table.insert(released, i)
	end
	return CritterView.new({ rbx = roblox, fx = fx, models = models }),
		released,
		function()
			return leased
		end
end

return function(t)
	t.test("show clones the model into the leased viewport and aims a camera at it", function()
		local frame, parent = roblox.Instance.new("ViewportFrame"), roblox.Instance.new("Frame")
		local view, released = rig(frame)
		t.expect(view.show(parent, "gale_moth"), "shown")
		local camera = frame:FindFirstChildOfClass("Camera") :: any
		t.expect(frame.Parent == parent and frame:FindFirstChildOfClass("WorldModel"), "model")
		t.expect(frame.BackgroundTransparency == 1, "no square backing")
		local front = camera.CFrame
		view.turn(math.pi / 2)
		t.expect(camera.CFrame ~= front, "turn orbits the camera")
		view.drop()
		t.expect(released[1] == frame and #frame:GetChildren() == 0, "cleared and given back")
	end)

	t.test("no model, or the pool busy: false, and nothing held", function()
		local view, released, leased = rig(roblox.Instance.new("ViewportFrame"))
		t.expect(not view.show(roblox.Instance.new("Frame"), "nope") and leased() == 0, "no lease")
		local busy = rig(nil)
		t.expect(not busy.show(roblox.Instance.new("Frame"), "gale_moth"), "busy pool")
		view.drop()
		t.expect(#released == 0, "nothing to give back")
	end)
end
