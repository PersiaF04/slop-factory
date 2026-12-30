-- Icons (#1194): Kite Rush's paper-cut icon set. Every currency the game spends has its own
-- medallion, every shape is cut from a Theme token that differs from its coin so it reads, and
-- every rotated shape stays inside the round coin.
local Config = require("../games/kite-rush/Config")
local Defence = require("../templates/simulator/src/shared/Defence")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("every Kite Rush currency has its own icon, not the fallback coin", function()
		for _, currency in Config.currencies do
			local icon = Icons.currency(currency)
			t.expect(icon ~= Icons.ART.coin, `{currency} draws its own icon`)
		end
		t.expect(Icons.currency("Tickets") == Icons.ART.coin, "an unknown currency is a coin")
	end)

	t.test("every menu button has its own icon, distinct from the currencies", function()
		local seen = {}
		for _, name in Icons.MENU do
			local icon = Icons.menu(name)
			t.expect(not seen[icon], `{name} is its own art`)
			seen[icon] = true
		end
		for _, currency in Config.currencies do
			t.expect(not seen[Icons.currency(currency)], `{currency} is not a menu icon`)
		end
		t.expect(not pcall(Icons.menu, "nope"), "an unknown menu name errors")
	end)

	t.test("every drone typeId has its own icon, distinct and never the coin", function()
		local seen = {}
		for typeId in Defence.ENEMIES do
			local icon = Icons.drone(typeId)
			t.expect(icon ~= Icons.ART.coin, `{typeId} draws its own icon`)
			t.expect(not seen[icon], `{typeId} is not another drone's art`)
			seen[icon] = true
		end
		t.expect(Icons.drone("nope") == Icons.ART.coin, "an unknown typeId is a coin")
	end)

	t.test("event quest rewards map to their own drawn medallions", function()
		t.expect(Icons.reward({ currency = "Spice" }) == Icons.ART.spice_bag, "spice bag")
		t.expect(Icons.reward({ income = 5 }) == Icons.ART.breeze, "breeze boost")
		t.expect(Icons.reward({ hatch = 1 }) == Icons.ART.egg, "hatch egg")
		t.expect(Icons.reward({ title = "Dune Drifter" }) == Icons.ART.badge, "title badge")
		t.expect(Icons.reward({ hat = "desert_mask" }) == Icons.ART.mask, "mask hat")
		t.expect(Icons.reward({ currency = "Gems" }) == Icons.ART.gems, "currency fallback")
	end)

	t.test("every shape is a Theme token that differs from its medallion", function()
		for name, icon in Icons.ART do
			t.expect(Theme.base[icon.chit] ~= nil, `{name} medallion is a token`)
			-- A merged icon is one silhouette (Persia, 12-27: "the jump arrow ... one shape"):
			-- a flat-based head and its shaft, so two pieces; cut-paper icons keep three or more.
			t.expect(#icon.pieces >= (if icon.merge then 2 else 3), `{name} has enough cut shapes`)
			for i, piece in icon.pieces do
				t.expect(Theme.base[piece.tone] ~= nil, `{name}[{i}] tone is a token`)
				t.expect(piece.tone ~= icon.chit, `{name}[{i}] reads on its medallion`)
			end
		end
	end)

	t.test("every rotated shape stays on the round coin", function()
		for name, icon in Icons.ART do
			for i, piece in icon.pieces do
				local ex, ey = Icons.extent(piece)
				local dx = math.max(math.abs(piece.x - ex - 0.5), math.abs(piece.x + ex - 0.5))
				local dy = math.max(math.abs(piece.y - ey - 0.5), math.abs(piece.y + ey - 0.5))
				t.expect(dx <= 0.45 and dy <= 0.45, `{name}[{i}] inside the coin's square`)
				local cx, cy = piece.x - 0.5, piece.y - 0.5
				t.expect(math.sqrt(cx * cx + cy * cy) <= 0.3, `{name}[{i}] centred on the coin`)
			end
		end
	end)

	t.test("each raid phase has its own medallion (RaidPhases.ORDER)", function()
		local Phases = require("../templates/simulator/src/shared/RaidPhases")
		local seen = {}
		for _, phase in Phases.ORDER do
			local icon = Icons.raid(phase)
			t.expect(icon and not seen[icon], `{phase} wears its own art`)
			seen[icon] = true
		end
		t.expect(not pcall(Icons.raid, "nope"), "an unknown phase errors")
	end)

	t.test("extent turns with the shape", function()
		local ex, ey = Icons.extent({ x = 0.5, y = 0.5, w = 0.4, h = 0.1, r = 90, tone = "ink" })
		t.expect(math.abs(ex - 0.05) < 1e-9 and math.abs(ey - 0.2) < 1e-9, "a quarter turn swaps")
	end)
end
