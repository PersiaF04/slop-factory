-- Event chip medallions (#1188): every chip draws its own original paper-cut coin, each in
-- its own colour, every shape cut from a Theme token unlike its coin and kept on it.
local Art = require("../templates/simulator/src/shared/EventChipArt")
local Chips = require("../templates/simulator/src/shared/EventChips")
local Icons = require("../templates/simulator/src/shared/Icons")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	t.test("every chip has its own coin, in a colour no other chip uses", function()
		local seen = {}
		for _, id in Chips.ORDER do
			local art = Art[id]
			t.expect(art and Theme.base[art.chit], `{id} has a token-coloured coin`)
			t.expect(not seen[art.chit], `{id} has its own colour`)
			seen[art.chit] = true
			for name, icon in Icons.ART do
				t.expect(icon ~= art, `{id} is not a copy of the {name} icon`)
			end
		end
	end)

	t.test("every shape is a token unlike its coin and stays inside it", function()
		for id, art in Art do
			t.expect(#art.pieces >= 3, `{id} is drawn, not a plain coin`)
			for i, piece in art.pieces do
				t.expect(Theme.base[piece.tone] and piece.tone ~= art.chit, `{id} {i} reads`)
				local ex, ey = Icons.extent(piece)
				local reach = math.max(math.abs(piece.x - 0.5) + ex, math.abs(piece.y - 0.5) + ey)
				t.expect(reach <= 0.45, `{id} {i} stays on the coin ({reach})`)
			end
		end
	end)
end
