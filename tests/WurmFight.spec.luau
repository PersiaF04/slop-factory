-- The Mega-Wurm fight (#1756 W1): breach tells on the real path, knocks, stagger, plate, grade.
local F = require("../templates/simulator/src/shared/WurmFight")
local Path = require("../templates/simulator/src/shared/WurmPath")

local function over(p: any): number -- height over the bowl's sand
	return p.Y - Path.floor(p.X, p.Z)
end

return function(t)
	t.test(
		"every breach on the real path is told TELL seconds ahead, rising through the dunes",
		function()
			local head = function(at)
				return Path.head(7, at)
			end
			local list = F.breaches(head, 0, 120)
			t.expect(#list >= 3, `a two-minute eruption breaches more than twice ({#list})`)
			for _, b in list do
				t.expect(
					over(head(b.at - 0.1)) < F.SURFACE and over(head(b.at)) >= F.SURFACE,
					"rising through the sand"
				)
				t.expect(b.tell == b.at - F.TELL, "the plume leads it")
			end
		end
	)

	t.test("a breach knocks gliders near it only while it bursts", function()
		local b = { at = 10, x = 0, z = 0 }
		t.expect(F.knocked(b, 10, 0, 10.2) and not F.knocked(b, 15, 0, 10.2), "inside the radius")
		t.expect(
			not F.knocked(b, 0, 0, 9.9) and not F.knocked(b, 0, 0, 10 + F.BREACH_HIT + 0.1),
			"only during"
		)
	end)

	t.test("three different rings in the window stagger it; the plate hits for PLATE", function()
		t.expect(
			F.stagger({ { ring = 1, at = 1 }, { ring = 1, at = 2 }, { ring = 2, at = 3 } }, 3)
				== nil,
			"repeats don't count"
		)
		local log = { { ring = 1, at = 0 }, { ring = 2, at = 2 }, { ring = 3, at = 4 } }
		local open = F.stagger(log, 4)
		t.expect(open == 4 + F.STAGGER_FOR, "staggered from the last ring")
		t.expect(F.stagger(log, 7) == nil, "the first ring has left the window")
		t.expect(
			F.damage(open, 5) == F.PLATE and F.damage(open, 9.5) == 1 and F.damage(nil, 5) == 1,
			"plate damage"
		)
	end)

	t.test("knocks drain the team bar; stars on a win only", function()
		t.expect(F.bar(0, 4) == 1 and F.bar(8, 4) == 0 and F.bar(20, 4) == 0, "bar")
		t.expect(
			F.stars(true, 0, 4) == 3 and F.stars(true, 4, 4) == 2 and F.stars(true, 7, 4) == 1,
			"grades"
		)
		t.expect(F.stars(false, 0, 4) == 0, "a burrowed Wurm grades nothing")
	end)
end
