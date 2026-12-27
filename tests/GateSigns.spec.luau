-- Signposts at the hub's junctions (#1193): one beside each path where it leaves the plaza,
-- off the path and the scenery, its boards aimed at the nearest gates, nearest first.
local ZoneGates = require("../templates/simulator/src/shared/ZoneGates")

return function(t)
	t.test("a post stands beside its lane, its boards at the nearest gates first", function()
		local spots = { { zone = "a", x = 0, z = 100, angle = math.pi / 2 } }
		table.insert(spots, { zone = "b", x = 100, z = 0, angle = 0 })
		table.insert(spots, { zone = "c", x = -100, z = 0, angle = math.pi })
		table.insert(spots, { zone = "d", x = 71, z = 71, angle = math.pi / 4 })
		local P = ZoneGates.POST
		local post = ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, {})[1]
		t.expect(post.x == 100 * P.at[1] and post.z == P.sides[1], "beside the lane, off it")
		t.expect(#post.boards == P.boards and post.boards[1].zone == "b", "nearest first")
		t.expect(post.boards[2].zone == "d" and post.boards[3].zone == "a")
		local b = post.boards[1]
		t.expect(math.abs(b.angle - math.atan2(-post.z, 100 - post.x)) < 1e-9, "aimed at b")
		local wall = { { x = 70, z = 9, ex = 2, ez = 2 } } -- scenery on that side: the other side
		local other = ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, wall)[1]
		t.expect(other.z == -P.sides[1], "the other side")
		local wide = { { x = 70, z = 0, ex = 40, ez = 10 } } -- a wide path's planks: step out
		t.expect(ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, wide)[1].z == P.sides[2])
		local walled = { { x = 70, z = 0, ex = 40, ez = 40 } }
		t.expect(#ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, spots, walled) == 0, "left out")
		t.expect(#ZoneGates.posts({ x = 0, z = 0 }, 100, { 0 }, {}, {}) == 0, "no gates: none")
	end)
end
