-- The Sovereign's Sky-Fortress (#981): fallback deck, shield domes, the figure, gust pushes.
local roblox = require("@lune/roblox")
local RaidWorld = require("../templates/simulator/src/server/RaidWorld")

local v = roblox.Vector3.new

return function(t)
	t.test("without a tagged fortress a metal deck stands at the raid site", function()
		local root = roblox.Instance.new("Model")
		local centre = RaidWorld.site(roblox, root, nil)
		local deck = root:FindFirstChild("RaidDeck") :: any
		t.expect(deck and deck.CFrame.Position == v(0, 260, 300), "deck at (0, 260, 300)")
		t.expect(centre.Position == v(0, 262, 300), "centre on top of the deck")
		local fortress = { -- Lune's Model has no GetPivot; Roblox's does
			GetPivot = function()
				return roblox.CFrame.new(5, 300, 9)
			end,
		}
		t.expect(RaidWorld.site(roblox, root, fortress).Position == v(5, 300, 9), "tagged wins")
	end)
	t.test("shields alternate green and purple domes on pads, one per shield", function()
		local root = roblox.Instance.new("Model")
		local pads = RaidWorld.shields(roblox, root, roblox.CFrame.new(0, 0, 0), 5)
		t.expect(#pads == 5 and #root:FindFirstChild("RaidShields"):GetChildren() == 5)
		local a, b = pads[1].Dome.Color, pads[2].Dome.Color
		t.expect(a.G > a.R and b.B > b.G, "green then purple")
		t.expect(pads[1].Dome.Material == roblox.Enum.Material.ForceField, "energy dome")
	end)
	t.test("shield rings stay on the deck however full the server is", function()
		local one = RaidWorld.rings(5)
		t.expect(
			#one == 1 and one[1].radius == 30 and one[1].n == 5,
			"a small raid: one ring at 30"
		)
		local full = RaidWorld.rings(23) -- 10 players
		t.expect(#full == 2 and full[1].radius == 44 and full[2].radius == 28, "outer, then inner")
		t.expect(full[1].n + full[2].n == 23, "every shield placed")
		local pads =
			RaidWorld.shields(roblox, roblox.Instance.new("Model"), roblox.CFrame.new(), 23)
		for _, pad in pads do
			local p = pad.CFrame.Position
			t.expect(math.max(math.abs(p.X), math.abs(p.Z)) + 6 <= 52, "inside the deck's walls")
		end
		t.expect(#pads == 23)
	end)
	t.test("the Iron Sovereign wears a dented saucepan and a tiny purple cape", function()
		local model = RaidWorld.sovereign(roblox, roblox.Instance.new("Model"), roblox.CFrame.new())
		for _, name in { "Saucepan", "Handle", "Dent", "Cape", "Body" } do
			t.expect(model:FindFirstChild(name) ~= nil, name)
		end
		t.expect(model.Body.Material == roblox.Enum.Material.Foil, "foil armour")
		t.expect(model.Cape.Size.X <= 4, "a tiny cape")
	end)
	t.test(
		"a gust ring pushes outward only those on its edge; falls land on the nearest",
		function()
			local c, ring = v(0, 0, 0), RaidWorld.gust(roblox, nil, roblox.CFrame.new())
			t.expect(
				not ring.CanCollide and ring.Material == roblox.Enum.Material.Neon,
				"a soft ring"
			)
			local push = RaidWorld.push(roblox, c, 20, v(21, 1, 0))
			t.expect(push and push.X > 0 and push.Y > 0 and push.Z == 0, "outward and a little up")
			t.expect(RaidWorld.push(roblox, c, 20, v(5, 0, 0)) == nil, "inside the ring: calm")
			t.expect(RaidWorld.push(roblox, c, 20, v(20, 40, 0)) == nil, "far above: calm")
			local spots = { v(0, 0, 0), v(100, 0, 0) }
			t.expect(RaidWorld.nearest(spots, v(90, -200, 0)) == spots[2], "closest island")
		end
	)
end
