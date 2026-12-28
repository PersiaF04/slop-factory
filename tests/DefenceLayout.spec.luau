-- The Critter Defence board contract (#1611 redesign): routes, the branch's join, and pads
-- that sit clear of every path, inside the plateau and apart from each other.
local L = require("../templates/simulator/src/shared/DefenceLayout")

return function(t)
	t.test("the main route is long enough to defend and the branch rejoins it", function()
		local main, branch = L.length("main"), L.length("branch")
		t.expect(main >= 400 and main <= 480, "main " .. main)
		local m, b = L.ROUTES.main, L.ROUTES.branch
		t.expect(b[1].x == m[1].x and b[1].z == m[1].z, "both leave the Seam")
		t.expect(b[#b].x == m[#m].x and b[#b].z == m[#m].z, "both reach the Anchor")
		t.expect(branch < main, "the branch is the shortcut: " .. branch)
	end)
	t.test("at walks the route and clamps at both ends", function()
		local x, z = L.at("main", 0)
		t.expect(x == -80 and z == -55, "Seam")
		x, z = L.at("main", 1e6)
		t.expect(x == 80 and z == 45, "Anchor")
		local _, _, hx, hz = L.at("main", 10)
		t.expect(hx == 1 and hz == 0, "the straight heads east")
		x, z = L.at("main", 130 + 13)
		t.expect(x == 50 and z == -42, "half-way down the S-bend's turn")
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
	t.test("the S-bend pads cover both legs", function()
		for _, id in { 4, 5, 6 } do
			local p = L.PADS[id]
			t.expect(math.abs(p.z + 55) == 13 and math.abs(p.z + 29) == 13, `pad {id}`)
		end
	end)
end
