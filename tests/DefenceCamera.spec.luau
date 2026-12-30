-- DefenceCamera (#1893): the board-shot framing math, left until the module goes (the run
-- now keeps the player's own camera; the session hold went with its mount).
local DefenceCamera = require("../templates/simulator/src/client/DefenceCamera")
local DefenceMaps = require("../templates/simulator/src/shared/DefenceMaps")

local CX, CZ, HX, HZ = DefenceCamera.bounds(DefenceMaps.MAPS.meadow)

-- The board's projected NDC box under the frame for a viewport: nothing past the
-- HUD-free rect.
local function fits(vw: number, vh: number): (number, number, number, number)
	local d, nx, ny = DefenceCamera.frame(HX, HZ, 70, vw, vh)
	local tanV = math.tan(math.rad(35))
	local tanH = tanV * vw / vh
	local wNdc = (HX / d) / tanH -- the board's half-width as an NDC share
	local hNdc = (HZ * math.cos(DefenceCamera.PITCH) / d) / tanV
	return nx - wNdc, nx + wNdc, ny - hNdc, ny + hNdc
end

return function(t)
	-- Meadow's routes span (-161..151) x (-121..111) padded: centre (-5,-5), a narrower
	-- field than the old arena bbox, so trees don't widen the shot.
	t.test("the path's bounds cover every route, not the arena's trees", function()
		t.expect(HX == 156 and HZ == 116, `{HX}x{HZ} half-extents`)
		t.expect(CX == -5 and CZ == -5, "centred just off the board origin")
		t.expect(DefenceCamera.PITCH == math.rad(60), "the steeper 60° pitch")
	end)

	-- On each device the board's projection must sit inside the px rect left after the
	-- side cards, the top strip and the tray: the edges land inside it either way.
	t.test("the board fits the HUD-free rect on the A06, iPhone 17 Pro and iPad", function()
		for _, d in { { 800, 360, "a06" }, { 874, 402, "iphone17pro" }, { 1180, 820, "ipad" } } do
			local vw, vh = d[1], d[2]
			local l, r, b, tp = fits(vw, vh)
			local limL = (2 * DefenceCamera.SIDE / vw - 1)
			local limR = -limL
			local limB = 2 * DefenceCamera.TRAY - 1
			local limT = 1 - 2 * DefenceCamera.TOP
			t.expect(l >= limL, `{d[3]}: the path's west edge shows right of the cards`)
			t.expect(r <= limR, `{d[3]}: the path's east edge clears the cards`)
			t.expect(b >= limB, `{d[3]}: the Anchor clears the tray`)
			t.expect(tp <= limT, `{d[3]}: the Seam clears the chip strip`)
		end
	end)
end
