--!strict
-- Starfall Catch's drop bodies (#1756 S4, #1807): the part factory behind
-- client/StarfallView. The server holds no star parts — the view draws the round's drops
-- from the seed, and each kind's body is built once and pooled, never recreated per drop.
--
--   star  — a warm paper star with a short falling streak
--   gold  — bigger and gold; a sparkle emitter bursts through the FxPool budget on lease
--   shard — a jagged dark-violet wedge pair: reads "avoid" at a glance
--
-- Every body also carries `ring`: a flat floor cylinder under the drop, telegraphing the
-- landing spot for its last second. REACH mirrors server/StarfallRound.luau (the client
-- can't require a server module; the spec asserts the two stay equal).

local StarfallDrops = {}

StarfallDrops.REACH = 4 -- StarfallRound.REACH: the ring's radius and the catch's reach

-- Each part: { class, shape|nil, size, offset, colour }; offsets sit under the body's pose.
-- A spec is a mixed tuple, so it is typed loosely (the same trick as DefenceDrones' LOOK).
local LOOK: { [string]: { { any } } } = {
	star = {
		{ "Part", "Ball", { 1.4, 1.4, 1.4 }, { 0, 0, 0 }, "#f2e7cf" },
		{ "Part", "Cylinder", { 0.4, 2.6, 0.4 }, { 0, 1.6, 0 }, "#e8d9b0" },
	},
	gold = {
		{ "Part", "Ball", { 2.2, 2.2, 2.2 }, { 0, 0, 0 }, "#d8b13c" },
		{ "Part", "Ball", { 0.9, 0.9, 0.9 }, { 0, 1.6, 0 }, "#ffe9a8" },
	},
	shard = {
		{ "WedgePart", nil, { 1.2, 3, 1.2 }, { 0, 0.6, 0 }, "#4a3a6e" },
		{ "WedgePart", nil, { 0.9, 1.8, 0.9 }, { 0.6, -0.5, 0.4 }, "#352a52" },
	},
}
StarfallDrops.LOOK = table.freeze(LOOK)

export type Body = {
	model: any, -- the Model holding everything
	parts: { { part: any, offset: any } }, -- look parts + their offsets, for BulkMoveTo
	ring: any, -- the flat floor cylinder (Transparency 1 until the last second)
	sparkle: any?, -- the gold body's emitter (nil on star and shard)
	kind: string,
}

-- One pooled body: a Model of the look's parts, a flat ring under it, a sparkle on gold.
function StarfallDrops.build(kind: string, rbx: any): Body
	local model = rbx.Instance.new("Model")
	model.Name = `Drop_{kind}`
	local v, parts = rbx.Vector3.new, {}
	for _, spec in LOOK[kind] do
		local part = rbx.Instance.new(spec[1])
		part.Anchored, part.CanCollide = true, false
		if spec[2] then
			part.Shape = rbx.Enum.PartType[spec[2]]
		end
		part.Size, part.Color, part.Parent =
			v(spec[3][1], spec[3][2], spec[3][3]), rbx.Color3.fromHex(spec[5]), model
		table.insert(
			parts,
			{ part = part, offset = rbx.CFrame.new(spec[4][1], spec[4][2], spec[4][3]) }
		)
	end
	local sparkle
	if kind == "gold" then
		sparkle = rbx.Instance.new("ParticleEmitter")
		sparkle.Name, sparkle.Enabled, sparkle.Parent = "Sparkle", false, parts[1].part
	end
	local ring = rbx.Instance.new("Part")
	ring.Name, ring.Shape = "Ring", rbx.Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide = true, false
	ring.Size = v(0.2, StarfallDrops.REACH * 2, StarfallDrops.REACH * 2)
	ring.Color, ring.Transparency, ring.Parent = rbx.Color3.fromHex("#f2e7cf"), 1, model
	return { model = model, parts = parts, ring = ring, sparkle = sparkle, kind = kind }
end

return StarfallDrops
