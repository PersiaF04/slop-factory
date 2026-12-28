-- The Starfall Bowl's updrafts (#1807): a vent lifts toward RISE, out of it the player glides no
-- faster than GLIDE, and on the floor nothing changes (walking, jumping and landing are untouched).
local Lift = require("../templates/simulator/src/client/StarfallLift")

return function(t)
	local vents = { { 30, 0, 4, 34 } } -- x, z, radius, top
	t.test("inside a vent the root eases up toward RISE, until the column's top", function()
		local vy = Lift.velocity(vents, { 31, 5, 1 }, 0)
		t.expect(vy > 0 and vy < Lift.RISE, tostring(vy))
		for _ = 1, 60 do
			vy = Lift.velocity(vents, { 31, 5, 1 }, vy)
		end
		t.expect(math.abs(vy - Lift.RISE) < 0.1, "settles at RISE")
		t.expect(Lift.velocity(vents, { 31, 40, 1 }, 10) == 10, "above the top it lets go")
	end)
	t.test(
		"out of a vent, high up, the fall is capped at GLIDE; low or rising is untouched",
		function()
			t.expect(Lift.velocity(vents, { 0, 20, 0 }, -30) == Lift.GLIDE, "glides")
			t.expect(Lift.velocity(vents, { 0, 20, 0 }, -3) == -3, "slower falls stay")
			t.expect(Lift.velocity(vents, { 0, 20, 0 }, 12) == 12, "a jump's rise stays")
			t.expect(Lift.velocity(vents, { 0, 2, 0 }, -30) == -30, "near the floor it lands")
		end
	)
end
