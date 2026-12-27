-- RarityCues (#1196): every rarity tier has its own pattern and medallion (never colour
-- alone), and its stripes fit one UIGradient.
local Config = require("../games/kite-rush/Config")
local Icons = require("../templates/simulator/src/shared/Icons")
local RarityCues = require("../templates/simulator/src/shared/RarityCues")
local Theme = require("../templates/simulator/src/shared/Theme")

return function(t)
	local rarities = Config.collection.rarities

	t.test("each Kite Rush rarity gets its own tier, pattern and medallion", function()
		local patterns, icons = {}, {}
		for i, r in rarities do
			local cue = RarityCues.cue(rarities, r.name)
			t.expect(cue.tier == math.min(i, #RarityCues.PATTERNS), `{r.name} tier`)
			local shape = #cue.layers
			for _, layer in cue.layers do
				shape ..= `/{layer.rotation}`
			end
			t.expect(not patterns[shape] and not icons[cue.icon], `{r.name} is its own cue`)
			patterns[shape], icons[cue.icon] = true, true
		end
		t.expect(RarityCues.tier(rarities, "Nope") == 1, "an unknown rarity is the commonest")
		local many = table.clone(rarities)
		for i = 1, 3 do
			table.insert(many, { name = `Extra{i}` })
		end
		t.expect(RarityCues.tier(many, "Extra3") == #RarityCues.PATTERNS, "rarer tiers clamp")
	end)

	t.test("stripe keypoints step from clear to ink inside one UIGradient", function()
		for _, pattern in RarityCues.PATTERNS do
			for _, layer in pattern do
				local keys = RarityCues.keys(layer.bands, RarityCues.ALPHA)
				t.expect(#keys <= 20, "a UIGradient holds 20 keypoints")
				t.expect(keys[1][1] == 0 and keys[#keys][1] == 1, "spans the chip")
				for i = 2, #keys do
					t.expect(keys[i][1] > keys[i - 1][1], "times strictly rise")
				end
			end
		end
		local keys = RarityCues.keys(1, 0.3)
		t.expect(keys[3][2] == 0.7 and keys[2][2] == 1 and keys[5][2] == 1, "one ink band")
	end)

	t.test("every medallion shape is a token that reads on its coin and stays on it", function()
		for tier, icon in RarityCues.ICONS do
			t.expect(Theme.base[icon.chit] ~= nil, `tier {tier} medallion is a token`)
			t.expect(#icon.pieces >= 3, `tier {tier} has at least three cut shapes`)
			for i, piece in icon.pieces do
				t.expect(Theme.base[piece.tone] and piece.tone ~= icon.chit, `{tier}[{i}] reads`)
				local ex, ey = Icons.extent(piece)
				t.expect(ex <= 0.45 - math.abs(piece.x - 0.5), `{tier}[{i}] on the coin (x)`)
				t.expect(ey <= 0.45 - math.abs(piece.y - 0.5), `{tier}[{i}] on the coin (y)`)
			end
		end
	end)
end
