-- LoadingFly (#1427): the camera's fly-in into the hub after the loading screen's wipe.
local roblox = require("@lune/roblox")
local LoadingFly = require("../templates/simulator/src/first/LoadingFly")
local LoadingExit = require("../templates/simulator/src/first/LoadingExit")

local V = roblox.Vector3.new

return function(t)
	t.test(
		"the fly-in starts raised and further from the player than the resting camera",
		function()
			local rest, focus = V(0, 10, 20), V(0, 10, 0)
			local start = LoadingFly.from(roblox, rest, focus)
			t.expect(math.abs(start.Y - (rest.Y + LoadingFly.RISE)) < 1e-3, "RISE studs higher")
			t.expect(
				math.abs(start.Z - (rest.Z + LoadingFly.BACK)) < 1e-3,
				"BACK studs further away"
			)
			t.expect(math.abs(start.X) < 1e-3, "on the same side of the player")
		end
	)

	t.test("the pull-back follows the camera's side of the player", function()
		local start = LoadingFly.from(roblox, V(30, 0, 0), V(0, 0, 0))
		t.expect(math.abs(start.X - (30 + LoadingFly.BACK)) < 1e-3 and math.abs(start.Z) < 1e-3)
	end)

	t.test("a camera right on the player only rises, never NaN", function()
		local start = LoadingFly.from(roblox, V(5, 5, 5), V(5, 5, 5))
		t.expect(start == V(5, 5 + LoadingFly.RISE, 5), tostring(start))
	end)

	t.test("Lite gets the plain cross-fade, like reduced motion", function()
		t.expect(LoadingExit.style(false, true) == "fade")
		t.expect(LoadingExit.style(false, false) == "wipe" and LoadingExit.style(false) == "wipe")
	end)
end
