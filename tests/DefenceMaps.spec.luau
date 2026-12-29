-- Critter Defence goes big (#1893): the v2 maps are long, towers go anywhere that clears the
-- path, blocked ground and other towers, ledges lift range, and tunnels hide the path.
local M = require("../templates/simulator/src/shared/DefenceMaps")

return function(t)
	local map = M.MAPS.meadow
	t.test("the meadow's main route is about 1,100+ studs and the branch rejoins it", function()
		local main, branch = M.length(map, "main"), M.length(map, "branch")
		t.expect(main >= 1050 and main <= 1350, tostring(main))
		local ex, ez = M.at(map, "main", main)
		local bx, bz = M.at(map, "branch", branch)
		t.expect(ex == bx and ez == bz, "both end at the Anchor")
		t.expect(main > 2.3 * 460, "well over twice the old board's path")
	end)
	t.test("placement clears the path, blocked ground, the edge and other towers", function()
		t.expect(M.canPlace(map, 0, -108, {}) == false, "on the first leg")
		t.expect(select(2, M.canPlace(map, 0, -108, {})) == "path", "says why")
		t.expect(select(2, M.canPlace(map, 70, 80, {})) == "blocked", "the ravine")
		t.expect(select(2, M.canPlace(map, 158, 0, {})) == "edge", "off the board")
		t.expect(M.canPlace(map, -40, -90, {}), "open grass between the legs")
		t.expect(
			select(2, M.canPlace(map, -40, -90, { { -36, -88 } })) == "tower",
			"towers don't overlap"
		)
		t.expect(M.canPlace(map, -40, -90, { { -32, -90 } }), "beside a tower is fine")
	end)
	t.test("ledges lift range; the hill builds over its tunnel", function()
		t.expect(M.heightAt(map, 0, 0) == 12 and M.heightAt(map, 100, -40) == 0, "heights")
		t.expect(M.rangeBonus(12) == 1 + M.HIGH_GROUND and M.rangeBonus(0) == 1, "bonus")
		t.expect(M.canPlace(map, 0, -10, {}), "on the hill, over the tunnel")
		t.expect(select(2, M.canPlace(map, -60, -10, {})) == "path", "the open path beside it")
		local _, _, inTunnel = M.at(map, "main", 270 + 40 + 240 + 60 + 90 + 30)
		t.expect(inTunnel, "a drone under the hill is covered")
	end)
	t.test("nearCell returns a real placeable cell off a point", function()
		-- The tutorial's aim: a canPlace cell near the main route's first bend (#1893).
		local cell = M.nearCell(map, 120, -110, 48)
		t.expect(cell ~= nil, "a cell exists near the bend")
		t.expect(cell[1] % M.GRID == 0 and cell[2] % M.GRID == 0, "the cell rides the snap grid")
		t.expect(M.canPlace(map, cell[1], cell[2], {}), `the cell places: {cell[1]}, {cell[2]}`)
		local near2 = M.nearCell(map, 0, -108, 48) -- a point ON the path
		t.expect(
			near2 ~= nil and M.canPlace(map, near2[1], near2[2], {}),
			"a path point walks to the closest clear grass"
		)
		t.expect(
			M.nearCell(map, 70, 80, 4) == nil, -- the ravine: nothing in reach
			"no cell in reach: nil, not a wrong spot"
		)
	end)
	t.test("snap rounds to the grid", function()
		t.expect(M.snap(5.9) == 4 and M.snap(6.1) == 8 and M.snap(-3) == -4, "grid")
	end)
end
