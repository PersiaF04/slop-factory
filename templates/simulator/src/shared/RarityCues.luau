--!strict
-- RarityCues (#1196): colour-blind cues for a rarity, so its tier never rests on colour alone.
-- Each tier, commonest first as Config.collection.rarities lists them, gets its own pattern
-- (ink stripes laid over the rarity chip by stepped UIGradient transparency: no extra parts)
-- and its own paper-cut medallion in the shared/Icons format. The rarity word stays as well.
-- Pure, so a spec keeps every tier distinct; client/ui/RarityCue draws them.
--
--   local cue = RarityCues.cue(Config.collection.rarities, "Legendary")
--   cue.layers -> { { rotation = 45, keys = { { 0, 1 }, ... } }, ... }; cue.icon -> Icons Art

local RarityCues = {}

RarityCues.ALPHA = 0.3 -- how dark a stripe lays over the chip (its ink's opacity)

export type Layer = { rotation: number, bands: number }

-- Stripe layers per tier: rotation in degrees, bands across the chip (at most 4: a UIGradient
-- holds 20 keypoints). Plain, then one diagonal, then a crossed plaid, then a square check.
RarityCues.PATTERNS = table.freeze({
	table.freeze({} :: { Layer }), -- typed, so the plain tier's empty list says what it holds
	table.freeze({ table.freeze({ rotation = 45, bands = 3 }) }),
	table.freeze({
		table.freeze({ rotation = 45, bands = 3 }),
		table.freeze({ rotation = -45, bands = 3 }),
	}),
	table.freeze({
		table.freeze({ rotation = 0, bands = 4 }),
		table.freeze({ rotation = 90, bands = 4 }),
	}),
	-- The one-in-a-million tier (#888): three cross-hatch weaves, denser than Mythic's two.
	table.freeze({
		table.freeze({ rotation = 0, bands = 4 }),
		table.freeze({ rotation = 45, bands = 4 }),
		table.freeze({ rotation = 90, bands = 4 }),
	}),
})

local function p(
	x: number,
	y: number,
	w: number,
	h: number,
	r: number,
	tone: string,
	round: boolean?
)
	return table.freeze({ x = x, y = y, w = w, h = h, r = r, tone = tone, round = round })
end
-- One medallion per tier, more points the rarer: a pip, a diamond, a star, a burst.
local function icon(chit: string, pieces: { any })
	return table.freeze({ chit = chit, pieces = table.freeze(pieces) })
end
RarityCues.ICONS = table.freeze({
	icon("kraft", { -- a paper pip with an ink heart and a glint
		p(0.5, 0.5, 0.4, 0.4, 0, "paper", true),
		p(0.5, 0.5, 0.14, 0.14, 0, "ink", true),
		p(0.41, 0.4, 0.08, 0.08, 0, "chalk", true),
	}),
	icon("sky", { -- a cut diamond with a deep facet and a glint
		p(0.5, 0.5, 0.4, 0.4, 45, "paper"),
		p(0.5, 0.5, 0.18, 0.18, 45, "skyDeep"),
		p(0.42, 0.41, 0.06, 0.06, 45, "chalk"),
	}),
	icon("ink", { -- an eight-point gold star on a paper heart
		p(0.5, 0.5, 0.4, 0.4, 0, "premium"),
		p(0.5, 0.5, 0.4, 0.4, 45, "premium"),
		p(0.5, 0.5, 0.16, 0.16, 0, "paper", true),
	}),
	icon("close", { -- a twelve-point gold burst on a paper heart
		p(0.5, 0.5, 0.42, 0.42, 0, "premium"),
		p(0.5, 0.5, 0.42, 0.42, 30, "premium"),
		p(0.5, 0.5, 0.42, 0.42, 60, "premium"),
		p(0.5, 0.5, 0.16, 0.16, 0, "paper", true),
	}),
	icon("accent", { -- the million tier (#888): a gold ring with an aurora core
		p(0.5, 0.5, 0.46, 0.46, 0, "premium", true),
		p(0.5, 0.5, 0.34, 0.34, 0, "paper", true),
		p(0.5, 0.5, 0.18, 0.18, 0, "skyDeep", true),
		p(0.42, 0.41, 0.07, 0.07, 0, "chalk", true),
	}),
})

-- The tier of `rarity` in `rarities` (1 = commonest), clamped to the drawn tiers; an unknown
-- rarity is the commonest.
function RarityCues.tier(rarities: { { name: string } }, rarity: string): number
	for i, r in rarities do
		if r.name == rarity then
			return math.min(i, #RarityCues.PATTERNS)
		end
	end
	return 1
end

-- Stepped transparency keypoints { time, value } for `bands` ink stripes: clear between them.
function RarityCues.keys(bands: number, alpha: number): { { number } }
	local keys, step, e = { { 0, 1 } }, 1 / (2 * bands + 1), 0.001
	for k = 1, bands do
		local a, b = (2 * k - 1) * step, 2 * k * step
		table.insert(keys, { a, 1 })
		table.insert(keys, { a + e, 1 - alpha })
		table.insert(keys, { b, 1 - alpha })
		table.insert(keys, { b + e, 1 })
	end
	table.insert(keys, { 1, 1 })
	return keys
end

-- The cue for one rarity: its stripe layers (with keypoints) and its medallion.
function RarityCues.cue(rarities: { { name: string } }, rarity: string)
	local tier = RarityCues.tier(rarities, rarity)
	local layers = {}
	for _, layer in RarityCues.PATTERNS[tier] do
		local keys = RarityCues.keys(layer.bands, RarityCues.ALPHA)
		table.insert(layers, { rotation = layer.rotation, keys = keys })
	end
	return { tier = tier, layers = layers, icon = RarityCues.ICONS[tier] }
end

return table.freeze(RarityCues)
