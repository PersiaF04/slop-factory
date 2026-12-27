-- PerkStrings (#1179): the perk tree's kite strings, under the Lune roblox fake. Locked
-- strings hang slack and pale; opened ones pull taut, and re-hanging reuses every piece.
local roblox = require("@lune/roblox")
local PerkStrings = require("../templates/simulator/src/client/ui/PerkStrings")
local PerkTree = require("../templates/simulator/src/shared/PerkTree")
local Config = require("../games/kite-rush/Config")
local Theme = require("../templates/simulator/src/shared/Theme")

local function count(parent: any): (number, number)
	local slack, taut = 0, 0
	for _, piece in parent:GetChildren() do
		if piece.Size.Y.Offset == PerkStrings.WIDTH.open then
			taut += 1
		else
			slack += 1
		end
	end
	return slack, taut
end

return function(t)
	t.test("every need is a string; they pull taut as perks open, reusing their pieces", function()
		local parent = roblox.Instance.new("Frame")
		local spots = PerkTree.layout(Config)
		local strings = PerkStrings.new(
			{ rbx = roblox, theme = Theme, tree = PerkTree },
			Config,
			parent,
			function(id)
				return { x = spots[id].col * 100, y = spots[id].row * 80 }
			end
		)
		local edges = 0
		for _, node in PerkTree.nodes(Config) do
			edges += #(node.needs or {})
		end
		strings.hang({ perkTree = {} })
		local slack, taut = count(parent)
		t.expect(slack == edges * PerkStrings.SEGMENTS and taut == 0, `{slack} slack, {taut} taut`)
		strings.hang({ perkTree = { gust = 1 } })
		slack, taut = count(parent)
		t.expect(taut == 2 * PerkStrings.SEGMENTS, "First Gust opens its two strings")
		t.expect(slack + taut == edges * PerkStrings.SEGMENTS, "no new pieces on a re-hang")
	end)

	t.test("a slack string hangs below its chord, a taut one nearly on it", function()
		local parent = roblox.Instance.new("Frame")
		local at = { gust = { x = 0, y = 0 }, tailwind = { x = 120, y = 0 } }
		local strings = PerkStrings.new(
			{ rbx = roblox, theme = Theme, tree = PerkTree },
			Config,
			parent,
			function(id)
				return at[id] or { x = 1000, y = 1000 } -- the other kites, far away
			end
		)
		local function lowest(data)
			strings.hang(data)
			local y = 0
			for _, piece in parent:GetChildren() do
				if math.abs(piece.Position.X.Offset - 60) < 12 then
					y = math.max(y, piece.Position.Y.Offset)
				end
			end
			return y
		end
		local slack, taut = lowest({ perkTree = {} }), lowest({ perkTree = { gust = 1 } })
		t.expect(slack > 12 and taut < 4, `slack {slack}, taut {taut}`)
	end)
end
