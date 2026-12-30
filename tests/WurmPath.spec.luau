-- The Mega-Wurm's path (#1017, #1164): it surfaces and burrows at changing spots in the breach
-- pit's bowl, a sand ripple telegraphs each breach where it will happen, each eruption differs,
-- and its four rings orbit the head at the ring distance.
local WurmPath = require("../templates/simulator/src/shared/WurmPath")

-- An eruption's breaches: when the head rises through the sand, and where.
local function breaches(seed: number, from: number, length: number): { any }
	local out, prev = {}, nil
	for s = 0, length, 0.1 do
		local head = WurmPath.head(seed, from + s)
		local above = head.Y > WurmPath.floor(head.X, head.Z)
		if above and prev == false then
			table.insert(out, { at = from + s, X = head.X, Z = head.Z })
		end
		prev = above
	end
	return out
end

return function(t)
	t.test("it breaches and burrows at changing spots inside the bowl", function()
		local from, c, pit = 1e9, WurmPath.CENTRE, WurmPath.PIT
		local rim = math.sqrt(pit.radius ^ 2 - pit.up ^ 2)
		local high, deepest = -math.huge, math.huge
		for s = 0, 180, 0.25 do
			local head = WurmPath.head(7, from + s)
			local r = math.sqrt((head.X - c[1]) ^ 2 + (head.Z - c[2]) ^ 2)
			t.expect(r < rim, `inside the rim: {r}`)
			local over = head.Y - WurmPath.floor(head.X, head.Z)
			high, deepest = math.max(high, over), math.min(deepest, over)
		end
		t.expect(
			high > WurmPath.PEAK - 1 and deepest <= -WurmPath.DEPTH + 1e-6,
			`{deepest}..{high}`
		)
		local out = breaches(7, from, 180)
		t.expect(#out >= 9, `{#out} breaches in an eruption`) -- one every DIVE seconds
		for i = 2, #out do
			local gap = math.sqrt((out[i].X - out[i - 1].X) ^ 2 + (out[i].Z - out[i - 1].Z) ^ 2)
			t.expect(gap > 20, `breach {i} only {gap} studs from the last`)
		end
		local other = breaches(8, from, 40)[1]
		t.expect(math.abs(other.X - out[1].X) + math.abs(other.Z - out[1].Z) > 10, "a new walk")
	end)
	t.test("a sand ripple telegraphs every breach, where it breaks through", function()
		for _, b in breaches(3, 1e9, 180) do
			local ripple = WurmPath.ripple(3, b.at - 1)
			t.expect(ripple ~= nil, `no ripple 1 s before the breach at {b.at}`)
			local off = math.sqrt((ripple.X - b.X) ^ 2 + (ripple.Z - b.Z) ^ 2)
			t.expect(off < 12, `ripple {off} studs off the breach`)
			t.expect(ripple.Y == WurmPath.floor(ripple.X, ripple.Z) and ripple.t > 0.5, "on sand")
			t.expect(WurmPath.ripple(3, b.at + 2) == nil, "gone once it's out")
		end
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
