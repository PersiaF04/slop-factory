--!strict
-- Art prompts (#756): the art-kit pieces to generate for a game, one per world anchor, each with
-- the tool that makes it (a whole `scene`, one `mesh`, `procedural` parts tinted in game, or a
-- flat `image` such as a store icon), a text prompt built from the spec, and the anchor's
-- bounding box in studs (x, y, z), or an image's width and height in pixels. A template can give its
-- own list in templates/<t>/art.luau; every other template gets `Prompts.default`. Anchor names
-- follow the #755 marker tags (Spawn, TrainPad, HatchStation, Shop, ZoneGate) plus `Zone:<n>`
-- areas and `Collectible:<id>` / `Enemy:<id>` models (a template's own list can name them more
-- closely, such as `Pet:<id>`). Prompts use only the spec's own (IP-guarded) names, never another
-- game, franchise, character or brand.
local serde = require("@lune/serde")

local Prompts = {}

export type Piece = { anchor: string, tool: string, prompt: string, size: { number } }

Prompts.TOOLS = { "image", "mesh", "procedural", "scene" }

-- Templates with their own list; the rest use the default.
Prompts.TEMPLATES = {
	simulator = require("../../../templates/simulator/art"),
} :: { [string]: { pieces: (spec: any, kit: any) -> { Piece } } }

-- The shared look every prompt ends with: the spec's theme and the rules for original art.
function Prompts.style(spec: any): string
	local theme = spec.theme or {}
	local colours = if theme.primary and theme.accent
		then `main colour {theme.primary}, accent {theme.accent}`
		else "a bright cheerful palette"
	return `chunky stylised low-poly look, soft rounded shapes, {colours}; original design, no text or logos`
end

-- Every template: a spawn pad, one area per spec zone and one model per collectible and enemy
-- (the same slots as art.yaml), so even a template without art.luau has a list to generate.
function Prompts.default(spec: any): { Piece }
	local style, name = Prompts.style(spec), spec.name
	local pieces: { Piece } = {
		{
			anchor = "Spawn",
			tool = "procedural",
			size = { 8, 1, 8 },
			prompt = `A round spawn pad where players arrive in {name}, {style}.`,
		},
	}
	local zones = if type(spec.zones) == "table" then spec.zones else {}
	for index, zone in zones do
		table.insert(pieces, {
			anchor = `Zone:{index}`,
			tool = "scene",
			size = { 80, 30, 80 },
			prompt = `The {zone.name or zone.id} area of {name}, area {index} of {#zones}: a wide walkable ground with scenery around its edge, {style}.`,
		})
	end
	-- Collectibles stay neutral (a pet, a sash or a crop): the prompt leans only on the name.
	local collectibles = spec.collection and spec.collection.collectibles or {}
	for _, list in
		{
			{ "Collectible", collectibles, { 2, 2, 2 } },
			{ "Enemy", spec.enemies or {}, { 4, 6, 4 } },
		}
	do
		for _, entry in list[2] do
			local kind = if list[1] == "Enemy" then "An enemy creature" else "A collectible"
			table.insert(pieces, {
				anchor = `{list[1]}:{entry.id}`,
				tool = "mesh",
				size = list[3],
				prompt = `{kind} called {entry.name or entry.id}, its look drawn only from that name, {style}.`,
			})
		end
	end
	return pieces
end

-- The game's list, sorted by anchor; errors if a template's list breaks the piece shape.
function Prompts.build(template: string, spec: any): any
	local own = Prompts.TEMPLATES[template]
	local pieces = if own then own.pieces(spec, Prompts) else Prompts.default(spec)
	for _, piece in pieces do
		assert(table.find(Prompts.TOOLS, piece.tool), `{piece.anchor}: unknown tool {piece.tool}`)
		local image = piece.tool == "image"
		assert(#piece.size == (if image then 2 else 3), `{piece.anchor}: bad size for {piece.tool}`)
		for _, n in piece.size do
			assert(n > 0, `{piece.anchor}: size must be positive`)
		end
	end
	table.sort(pieces, function(a, b)
		return a.anchor < b.anchor
	end)
	return { game = spec.slug, template = template, pieces = pieces }
end

-- games/<slug>/art.prompts.json: keys sorted by the encoder, so the file is stable.
function Prompts.json(doc: any): string
	return serde.encode("json", doc, true) .. "\n"
end

return Prompts
