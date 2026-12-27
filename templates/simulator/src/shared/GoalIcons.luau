--!strict
-- The Goals board's paper-cut icons (#1178): original art drawn from rectangles, no emoji and no
-- image assets. Each goal kind earns a medallion cut from a Theme.base token, with shapes laid
-- on it in its Scale (0..1, centre anchored): `r` is Rotation in degrees, `round` a pill or
-- oval, `tone` the Theme.base token the shape is cut from. Pure, so a spec keeps them on the coin.
local GoalIcons = {}

export type Piece = {
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?,
}

-- The medallion's token for each kind (GoalBoard.KINDS).
GoalIcons.TONE = table.freeze({
	upgrade = "accent",
	egg = "sky",
	zone = "buy",
	rebirth = "premium",
	index = "skyDeep",
})

local function p(
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?
): Piece
	return table.freeze({ x = x, y = y, w = w, h = h, r = r, tone = tone, round = round })
end
GoalIcons.SHAPES = table.freeze({
	upgrade = table.freeze({ -- an arrow up: the next level
		p(0.5, 0.6, 0.16, 0.44, 0, "ink", true),
		p(0.39, 0.36, 0.15, 0.36, 45, "ink", true),
		p(0.61, 0.36, 0.15, 0.36, -45, "ink", true),
	}),
	egg = table.freeze({ -- a speckled egg with a paper band
		p(0.5, 0.54, 0.5, 0.66, 0, "paper", true),
		p(0.5, 0.6, 0.5, 0.1, 0, "accent"),
		p(0.42, 0.38, 0.1, 0.1, 0, "ink", true),
		p(0.58, 0.76, 0.08, 0.08, 0, "ink", true),
	}),
	zone = table.freeze({ -- a flag on its pole: new ground
		p(0.36, 0.52, 0.08, 0.64, 0, "ink"),
		p(0.57, 0.36, 0.36, 0.26, 0, "paper"),
		p(0.4, 0.84, 0.32, 0.08, 0, "ink", true),
	}),
	rebirth = table.freeze({ -- a kite diamond with its spars and tail
		p(0.5, 0.44, 0.44, 0.44, 45, "paper"),
		p(0.5, 0.44, 0.05, 0.58, 0, "ink"),
		p(0.5, 0.44, 0.58, 0.05, 0, "ink"),
		p(0.5, 0.84, 0.05, 0.16, 0, "ink"),
	}),
	index = table.freeze({ -- an open book: every critter found
		p(0.33, 0.5, 0.3, 0.56, 0, "paper"),
		p(0.67, 0.5, 0.3, 0.56, 0, "paper"),
		p(0.5, 0.5, 0.06, 0.62, 0, "ink"),
	}),
})

-- The shapes for a kind; an unknown kind draws the book.
function GoalIcons.shapes(kind: string): { Piece }
	return GoalIcons.SHAPES[kind] or GoalIcons.SHAPES.index
end

-- How far a rotated shape reaches from its centre, in medallion Scale (x, y).
function GoalIcons.extent(piece: Piece): (number, number)
	local a = math.rad(piece.r)
	local c, s = math.abs(math.cos(a)), math.abs(math.sin(a))
	return (piece.w * c + piece.h * s) / 2, (piece.w * s + piece.h * c) / 2
end

return GoalIcons
