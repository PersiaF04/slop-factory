-- The Patchwork Sky's code-built pieces (#981): the Sovereign's fortress and the chunks.
local roblox = require("@lune/roblox")
local Patchwork = require("../templates/simulator/src/server/Patchwork")

local Material = roblox.Enum.Material

local function count(model: any, name: string): number
	local n = 0
	for _, child in model:GetChildren() do
		n += if child.Name == name then 1 else 0
	end
	return n
end

return function(t)
	t.test("the fortress is tagged metal with a saucepan tower, pivoted on its deck", function()
		local at = roblox.CFrame.new(0, 260, 300)
		local fortress = Patchwork.fortress(roblox, nil, at)
		t.expect(
			fortress:HasTag("SovereignFortress") and fortress.WorldPivot == at,
			"the raid's site"
		)
		t.expect(fortress.Deck.Material == Material.DiamondPlate, "DiamondPlate deck")
		local deckTop = fortress.Deck.CFrame.Position.Y + fortress.Deck.Size.X / 2
		t.expect(math.abs(deckTop - 260) < 1e-3, "the deck's top is the pivot")
		t.expect(fortress.Underside.Material == Material.CorrodedMetal, "CorrodedMetal underside")
		for _, name in { "Saucepan", "PanRim", "PanInside", "PanHandle" } do
			t.expect(fortress:FindFirstChild(name) ~= nil, name)
		end
		t.expect(fortress.Saucepan.Shape == roblox.Enum.PartType.Cylinder, "a round pan")
		t.expect(count(fortress, "Battlement") == 12, "battlements all round")
	end)
	t.test("each chunk is tagged, has a Beacon and its own mismatched material", function()
		local seen = {}
		for _, kind in Patchwork.CHUNKS do
			local chunk = Patchwork.chunk(roblox, nil, kind, roblox.CFrame.new(10, 200, 10))
			t.expect(chunk:HasTag("PatchworkChunk"), `{kind} tagged`)
			local beacon = chunk:FindFirstChild("Beacon")
			t.expect(
				beacon and beacon.Material == Material.Neon and not beacon.CanCollide,
				"beacon"
			)
			local ground = chunk:GetChildren()[1]
			t.expect(
				math.abs(ground.CFrame.Position.Y + ground.Size.Y / 2 - 200) < 1e-3,
				"top at the spot"
			)
			local key = `{ground.Material.Name}{ground.Color.R}`
			t.expect(not seen[key], `{kind} looks unlike the others`)
			seen[key] = true
		end
		local checker = Patchwork.chunk(roblox, nil, "checker", roblox.CFrame.new())
		t.expect(count(checker, "Tile") == 16, "a 4x4 checkerboard")
		t.expect(checker.Tile.Color ~= checker:GetChildren()[2].Color, "alternating squares")
	end)
end
