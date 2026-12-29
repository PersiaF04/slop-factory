-- The Critter Defence board contract (#1611 redesign): routes, the branch's join, and pads
-- that sit clear of every path, inside the plateau and apart from each other.
local L = require("../templates/simulator/src/shared/DefenceLayout")

return function(t)
	t.test("the main route is long enough to defend and the branch rejoins it", function()
		local main, branch = L.length("main"), L.length("branch")
		-- The drawn board is DefenceMaps' Meadow (#1893's 3x map): its long winding main route.
		t.expect(main >= 1150 and main <= 1300, "main " .. main)
		local m, b = L.ROUTES.main, L.ROUTES.branch
		t.expect(b[1].x == m[1].x and b[1].z == m[1].z, "both leave the Seam")
		t.expect(b[#b].x == m[#m].x and b[#b].z == m[#m].z, "both reach the Anchor")
		t.expect(branch < main, "the branch is the shortcut: " .. branch)
	end)
	t.test("at walks the route and clamps at both ends", function()
		local x, z = L.at("main", 0)
		t.expect(x == -150 and z == -110, "Seam") -- Meadow's Seam corner
		x, z = L.at("main", 1e6)
		t.expect(x == 140 and z == 100, "Anchor") -- Meadow's Anchor
		local _, _, hx, hz = L.at("main", 10)
		t.expect(hx == 1 and hz == 0, "the straight heads east")
		x, z = L.at("main", 270 + 20) -- the 270 stud straight, then 20 into the first turn
		t.expect(x == 120 and z == -90, "half-way down the first turn")
	end)
	t.test("pads stand clear of the channel, on the plateau, apart", function()
		local clear = L.PATH_WIDTH / 2 + L.PAD_SIZE / 2 + 1
		for _, p in L.PADS do
			for route in L.ROUTES do
				t.expect(L.gap(route, p.x, p.z) >= clear, `pad {p.id} too close to {route}`)
			end
			t.expect(math.abs(p.x) + L.PAD_SIZE / 2 <= L.SIZE.x / 2, `pad {p.id} off x`)
			t.expect(math.abs(p.z) + L.PAD_SIZE / 2 <= L.SIZE.z / 2, `pad {p.id} off z`)
			for _, q in L.PADS do
				if q.id > p.id then
					local d = math.sqrt((p.x - q.x) ^ 2 + (p.z - q.z) ^ 2)
					t.expect(d >= L.PAD_SIZE + 2, `pads {p.id} and {q.id} overlap`)
				end
			end
		end
		t.expect(#L.PADS == 12, "twelve pads")
	end)
	-- Meadow has no S-bend; the two-leg pad is now pad 12, between the branch and the west
	-- leg, both inside the shortest tower range (16).
	t.test("the corner pad covers the branch and the west leg", function()
		local p = L.PADS[12]
		t.expect(L.gap("branch", p.x, p.z) <= 16 and L.gap("main", p.x, p.z) <= 16, "pad 12")
	end)
end
