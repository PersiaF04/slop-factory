--!strict
-- Kite Rush's paper-cut icon set (#1194): original art drawn from Frames, no emoji and no image
-- assets. Each icon is a round medallion (`chit`, a Theme.base token) with paper shapes laid on
-- it in its Scale (0..1, centre anchored): `r` is Rotation in degrees, `round` a pill or oval,
-- `tone` the Theme.base token the shape is cut from. Pure, so a spec keeps every shape on its
-- coin; client/ui/IconArt turns one into Frames. Tones are token names, not colours, so an
-- event theme (Theme.event) recolours the whole set.
local Icons = {}

export type Piece = {
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?,
}
export type Art = { chit: string, pieces: { Piece } }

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
local function art(chit: string, pieces: { Piece }): Art
	return table.freeze({ chit = chit, pieces = table.freeze(pieces) })
end

Icons.ART = {
	breeze = art("sky", { -- three wind streaks and a leaf riding them
		p(0.44, 0.33, 0.46, 0.1, 0, "paper", true),
		p(0.54, 0.5, 0.6, 0.1, 0, "paper", true),
		p(0.42, 0.67, 0.4, 0.1, 0, "paper", true),
		p(0.71, 0.68, 0.22, 0.12, -35, "buy", true),
		p(0.71, 0.68, 0.16, 0.03, -35, "ink"),
	}),
	gems = art("skyDeep", { -- a cut gem: crown band, faceted body, a glint
		p(0.5, 0.56, 0.38, 0.38, 45, "sky"),
		p(0.5, 0.4, 0.5, 0.12, 0, "sky"),
		p(0.5, 0.47, 0.5, 0.04, 0, "ink"),
		p(0.5, 0.6, 0.12, 0.12, 45, "chalk"),
	}),
	static = art("premium", { -- a zigzag bolt
		p(0.57, 0.32, 0.13, 0.36, 28, "ink"),
		p(0.5, 0.5, 0.36, 0.11, -8, "ink"),
		p(0.43, 0.68, 0.13, 0.36, 28, "ink"),
	}),
	shards = art("sky", { -- a crystal cluster with a glint on the tallest
		p(0.5, 0.48, 0.16, 0.56, 6, "skyDeep"),
		p(0.32, 0.6, 0.12, 0.34, -20, "skyDeep"),
		p(0.68, 0.62, 0.12, 0.3, 22, "skyDeep"),
		p(0.47, 0.38, 0.04, 0.2, 6, "chalk"),
	}),
	spice = art("paper", { -- a chilli with its green cap and stem
		p(0.47, 0.57, 0.24, 0.52, -32, "close", true),
		p(0.61, 0.33, 0.2, 0.09, -32, "buy", true),
		p(0.64, 0.26, 0.06, 0.14, 20, "buy"),
		p(0.41, 0.54, 0.05, 0.22, -32, "chalk", true),
	}),
	coin = art("premium", { -- any other currency: a stamped paper coin
		p(0.5, 0.5, 0.56, 0.56, 0, "paper", true),
		p(0.5, 0.5, 0.36, 0.36, 0, "kraft", true),
		p(0.5, 0.5, 0.08, 0.24, 0, "paper"),
	}),
} :: { [string]: Art }

-- The icon for a Config currency name; one the set doesn't draw is the stamped coin.
function Icons.currency(name: string): Art
	return Icons.ART[string.lower(name)] or Icons.ART.coin
end

-- How far a rotated shape reaches from its centre, in medallion Scale (x, y).
function Icons.extent(piece: Piece): (number, number)
	local a = math.rad(piece.r)
	local c, s = math.abs(math.cos(a)), math.abs(math.sin(a))
	return (piece.w * c + piece.h * s) / 2, (piece.w * s + piece.h * c) / 2
end

table.freeze(Icons.ART)
return table.freeze(Icons)
