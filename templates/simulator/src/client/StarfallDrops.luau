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
	shadow: any, -- the soft landing shadow drawn for the whole fall
	sparkle: any?, -- the gold body's emitter (nil on star and shard)
	kind: string,
}

-- One pooled body: a Model of the look's parts, a flat ring under it, a sparkle on gold.
-- The Blender model each kind clones from ReplicatedStorage.StarfallMeshes (#1873).
StarfallDrops.MESH = table.freeze({ star = "Star", gold = "GoldStar", shard = "Shard" })
-- Each kind's telegraph ring and glow: what's landing, not just where (theme tokens).
StarfallDrops.TONE = table.freeze({ star = "paper", gold = "premium", shard = "close" })

-- One pooled body: the kind's mesh from `meshes` (the StarfallMeshes folder) with a soft glow,
-- or the part look when there's no mesh (Lune specs, a place without the folder); a flat ring
-- under it in the kind's tone; a sparkle on gold. `tokens` is Theme.base. Under `lite`
-- (Effects: Lite) the mesh goes without its glow: a full round draws up to StarfallView.LIVE.
function StarfallDrops.build(
	kind: string,
	rbx: any,
	meshes: any?,
	tokens: any?,
	lite: boolean?
): Body
	local model = rbx.Instance.new("Model")
	model.Name = `Drop_{kind}`
	local v, parts = rbx.Vector3.new, {}
	local source = meshes and meshes:FindFirstChild(StarfallDrops.MESH[kind])
	local tone = rbx.Color3.fromHex(tokens and tokens[StarfallDrops.TONE[kind]] or "#f2e7cf")
	if source then
		local part = source:FindFirstChildWhichIsA("MeshPart"):Clone()
		part.Parent = model
		if not lite then
			local glow = rbx.Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness, glow.Parent = tone, 10, 1.4, part
		end
		table.insert(parts, { part = part, offset = rbx.CFrame.new() })
		-- Mesh assets can fail to resolve in a live client while their MeshPart instance
		-- still replicates. A small emissive core inside the mesh keeps every drop visible
		-- without replacing the Blender silhouette when it does load.
		local core = rbx.Instance.new("Part")
		core.Name, core.Shape = "VisibleCore", rbx.Enum.PartType.Ball
		core.Anchored, core.CanCollide, core.CanQuery = true, false, false
		core.Size = v(
			if kind == "gold" then 2.2 elseif kind == "shard" then 1.4 else 1.8,
			if kind == "gold" then 2.2 elseif kind == "shard" then 1.4 else 1.8,
			if kind == "gold" then 2.2 elseif kind == "shard" then 1.4 else 1.8
		)
		core.Color, core.Transparency, core.Parent = tone, 0.15, model
		if rbx.Enum.Material then
			core.Material = rbx.Enum.Material.Neon
		end
		table.insert(parts, { part = core, offset = rbx.CFrame.new() })
	end
	local specs: { { any } } = if source then {} else LOOK[kind]
	for _, spec in specs do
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
	ring.Color, ring.Transparency, ring.Parent = tone, 1, model
	if rbx.Enum.Material then
		ring.Material = rbx.Enum.Material.Neon
	end
	local shadow = rbx.Instance.new("Part")
	shadow.Name, shadow.Shape = "Shadow", rbx.Enum.PartType.Cylinder
	shadow.Anchored, shadow.CanCollide, shadow.CanQuery, shadow.CastShadow =
		true, false, false, false
	shadow.Size = v(0.12, StarfallDrops.REACH * 1.4, StarfallDrops.REACH * 1.4)
	shadow.Color = rbx.Color3.fromHex(tokens and tokens.ink or "#1e223c")
	shadow.Transparency, shadow.Parent = 1, model
	if rbx.Enum.Material then
		shadow.Material = rbx.Enum.Material.SmoothPlastic
	end
	return {
		model = model,
		parts = parts,
		ring = ring,
		shadow = shadow,
		sparkle = sparkle,
		kind = kind,
	}
end

return StarfallDrops
