--!strict
-- Shop card art (#1176): Kite Rush's own cut-paper icons as data, so a spec keeps every piece
-- inside its square and on a Theme colour. No images, no emoji: client/ui/ShopPanel lays each
-- shape out as a paper scrap (a Frame) on a disc of `back`, with an ink edge where `edge` is set.
--
-- A shape is { x, y, w, h, colour, rot?, round?, edge? }: centre and size as fractions of the
-- icon square, a Theme.base role, degrees clockwise, round = an ellipse, edge = an ink outline.

local ShopArt = {}

export type Shape = {
	x: number,
	y: number,
	w: number,
	h: number,
	colour: string,
	rot: number?,
	round: boolean?,
	edge: boolean?,
}
export type Icon = { back: string, shapes: { Shape } }

local function s(x, y, w, h, colour, rot, round, edge): Shape
	return table.freeze({
		x = x,
		y = y,
		w = w,
		h = h,
		colour = colour,
		rot = rot,
		round = round,
		edge = edge,
	})
end

-- Three chevrons climbing like a kite tail on a sky disc: the training upgrade.
local function chevrons(): { Shape }
	local out = { s(0.5, 0.5, 0.74, 0.74, "sky", 0, true) }
	for i, apex in { 0.2, 0.38, 0.56 } do
		local colour = if i == 3 then "premium" else "buy"
		table.insert(out, s(0.408, apex + 0.092, 0.26, 0.09, colour, -45, false, true))
		table.insert(out, s(0.592, apex + 0.092, 0.26, 0.09, colour, 45, false, true))
	end
	return table.freeze(out)
end

ShopArt.ICON = table.freeze({
	upgrade = table.freeze({
		back = "paper",
		shapes = chevrons(),
	}),
	-- A paper egg with a zigzag band and a shine.
	egg = table.freeze({
		back = "sky",
		shapes = table.freeze({
			s(0.5, 0.54, 0.5, 0.64, "paper", 0, true, true),
			s(0.36, 0.56, 0.1, 0.1, "accent", 45),
			s(0.46, 0.56, 0.1, 0.1, "accent", 45),
			s(0.56, 0.56, 0.1, 0.1, "accent", 45),
			s(0.66, 0.56, 0.08, 0.08, "accent", 45),
			s(0.41, 0.38, 0.08, 0.12, "chalk", -20, true),
		}),
	}),
	-- A floating sky island: a kraft rock under a grass slab, a cloud above it.
	zone = table.freeze({
		back = "sky",
		shapes = table.freeze({
			s(0.5, 0.62, 0.32, 0.32, "kraft", 45, false, true),
			s(0.5, 0.52, 0.6, 0.12, "buy", 0, false, true),
			s(0.36, 0.32, 0.22, 0.2, "chalk", 0, true),
			s(0.52, 0.27, 0.28, 0.26, "chalk", 0, true),
			s(0.67, 0.33, 0.2, 0.18, "chalk", 0, true),
		}),
	}),
	-- A gold paper bolt on a dark disc: passes and boosts.
	boost = table.freeze({
		back = "ink",
		shapes = table.freeze({
			s(0.57, 0.33, 0.14, 0.36, "premium", 20, false, true),
			s(0.5, 0.5, 0.32, 0.11, "premium", -20, false, true),
			s(0.43, 0.67, 0.14, 0.36, "premium", 20, false, true),
		}),
	}),
	-- A diamond kite on its cross spars, with two bows on the tail.
	kite = table.freeze({
		back = "sky",
		shapes = table.freeze({
			s(0.5, 0.42, 0.4, 0.4, "accent", 45, false, true),
			s(0.5, 0.42, 0.03, 0.54, "ink"),
			s(0.5, 0.42, 0.54, 0.03, "ink"),
			s(0.47, 0.79, 0.09, 0.09, "close", 45, false, true),
			s(0.55, 0.89, 0.08, 0.08, "premium", 45, false, true),
		}),
	}),
	-- A paper portal swirl: Zone Warp.
	warp = table.freeze({
		back = "ink",
		shapes = table.freeze({
			s(0.5, 0.5, 0.66, 0.66, "skyDeep", 0, true, true),
			s(0.5, 0.5, 0.44, 0.44, "sky", 0, true),
			s(0.5, 0.5, 0.22, 0.22, "chalk", 0, true),
		}),
	}),
})

-- What a Shop row sells -> its icon (ShopTabs.KIND names the kinds).
ShopArt.FOR = table.freeze({
	upgrade = "upgrade",
	egg = "egg",
	zone = "zone",
	warp = "warp",
	pass = "boost",
	kite = "kite",
	workshop = "kite",
})

function ShopArt.icon(kind: string): Icon
	return (ShopArt.ICON :: any)[(ShopArt.FOR :: any)[kind] or "boost"]
end

-- How far a shape reaches from its centre (a rotated piece reaches its half-diagonal).
function ShopArt.reach(shape: Shape): (number, number)
	if (shape.rot or 0) % 90 == 0 then
		return shape.w / 2, shape.h / 2
	end
	local r = math.sqrt(shape.w ^ 2 + shape.h ^ 2) / 2
	return r, r
end

return table.freeze(ShopArt)
