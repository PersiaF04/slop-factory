local fs = require("@lune/fs")
local Zones = require("../packages/framework/src/Zones")
local roblox = require("@lune/roblox")

return function(t)
	local box = Zones.box(
		roblox.CFrame.new(10, 0, 0) * roblox.CFrame.Angles(0, math.rad(45), 0),
		roblox.Vector3.new(4, 6, 8)
	)
	local ball = Zones.ball(roblox.Vector3.new(0, 0, 0), 5)

	t.test("a point inside, outside and on the edge of a rotated box", function()
		t.expect(box.contains(roblox.Vector3.new(10, 0, 0)), "center is inside")
		t.expect(box.contains(roblox.Vector3.new(50, 0, 50)) == false, "far point is outside")
		-- 45° yaw: world-x offset (sqrt2,0,0) lands exactly on the local diagonal edge.
		local edge = roblox.Vector3.new(10 + math.sqrt(2) * 2, 0, 0)
		t.expect(box.contains(edge), "on the edge counts as inside")
		t.expect(
			box.contains(roblox.Vector3.new(10 + math.sqrt(2) * 2 + 0.01, 0, 0)) == false,
			"just past"
		)
	end)

	t.test("a ball contains by radius from a Vector3 or a part position", function()
		t.expect(ball.contains(roblox.Vector3.new(0, 4.9, 0)))
		t.expect(ball.contains(roblox.Vector3.new(0, 5.1, 0)) == false)
		local part = { Position = roblox.Vector3.new(0, 0, 20) }
		t.expect(Zones.ball(part, 2).contains(roblox.Vector3.new(0, 0, 21.5)))
	end)

	t.test("step fires entered once while inside and exited once on leaving", function()
		local zones, inside = { box, ball }, {}
		local entered = Zones.step(zones, { p = roblox.Vector3.new(10, 0, 0) }, inside)
		t.expect(#entered.p == 1 and entered.p[1] == box, "entered the box only")
		entered = Zones.step(zones, { p = roblox.Vector3.new(10, 0.5, 0) }, inside)
		t.expect(entered.p == nil, "still inside: no re-fire")
		local exited
		entered, exited = Zones.step(zones, { p = roblox.Vector3.new(0, 0, 0) }, inside)
		t.expect(#exited.p == 1 and exited.p[1] == box, "left the box")
		t.expect(#entered.p == 1 and entered.p[1] == ball, "entered the ball")
	end)

	t.test("a key absent from positions exits every zone it was in and is dropped", function()
		local zones, inside = { box, ball }, {}
		Zones.step(
			zones,
			{ p = roblox.Vector3.new(0, 0, 0), q = roblox.Vector3.new(10, 0, 0) },
			inside
		)
		local _, exited = Zones.step(zones, { q = roblox.Vector3.new(10, 0, 0) }, inside)
		t.expect(#exited.p == 1 and exited.p[1] == ball, "p left the ball")
		t.expect(inside.p == nil, "p is gone from the state")
		t.expect(exited.q == nil, "q untouched")
	end)

	t.test("tycoon pads are zones: the server polls Zones.step, never .Touched", function()
		local server = fs.readFile("templates/tycoon/src/server/init.server.luau")
		t.expect(string.find(server, "Zones.step(", 1, true) ~= nil, "tycoon never polls zones")
		t.expect(string.find(server, ".Touched", 1, true) == nil, "tycoon still uses .Touched")
	end)
end
