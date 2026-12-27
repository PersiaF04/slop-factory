-- The Mega-Wurm's path (#1017): it circles the breach pit above the sand, each eruption differs, and
-- its four rings orbit the head at the ring distance.
local WurmPath = require("../templates/simulator/src/shared/WurmPath")

return function(t)
	t.test("the head circles 95-125 studs out and 15-75 up, rising and diving", function()
		local low, high = math.huge, -math.huge
		for s = 0, 180, 0.5 do
			local head = WurmPath.head(7, 1e9 + s)
			local c = WurmPath.CENTRE -- round the breach pit
			local r = math.sqrt((head.X - c[1]) ^ 2 + (head.Z - c[2]) ^ 2)
			t.expect(r >= 94.9 and r <= 125.1, `radius {r}`)
			low, high = math.min(low, head.Y), math.max(high, head.Y)
		end
		t.expect(low >= 15 and high <= 75 and high - low > 40, `{low}..{high}`)
		local a, b = WurmPath.head(7, 1e9), WurmPath.head(8, 1e9)
		t.expect(WurmPath.distance(a, b) > 10, "another eruption, another path")
	end)
	t.test("four rings orbit the head 12 studs out; the body trails behind", function()
		for i = 1, 4 do
			local gap = WurmPath.distance(WurmPath.ring(3, 5000, i), WurmPath.head(3, 5000))
			t.expect(math.abs(gap - WurmPath.RING_ORBIT) < 1e-6, `ring {i}: {gap}`)
		end
		local step = WurmPath.distance(WurmPath.segment(3, 5000, 1), WurmPath.head(3, 5000))
		t.expect(step > 4 and step < 14, `segments {step} apart`)
	end)
end
